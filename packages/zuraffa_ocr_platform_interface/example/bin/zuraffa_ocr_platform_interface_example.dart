import 'dart:async';
import 'dart:typed_data';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

void _expect(bool condition, String message) {
  if (!condition) {
    throw StateError('Assertion failed: $message');
  }
}

final class _FakeOcrPlatform extends OcrPlatform {
  _FakeOcrPlatform({this.available = true});

  final bool available;
  int disposeCalls = 0;

  @override
  bool get isAvailable => available;

  @override
  Future<void> register() async => registerOcrPlatform(this);

  @override
  Future<Result<OcrPlatformText, AppFailure>> recognize({
    required Uint8List imageBytes,
    required List<String> languages,
    required bool fast,
    required ZfaContext context,
  }) async => const Result.ok(
    OcrPlatformText(
      text: 'fake text',
      language: 'en-US',
      blocks: [
        OcrPlatformTextBlock(
          text: 'fake text',
          confidence: 0.9,
          left: 1,
          top: 2,
          width: 30,
          height: 12,
          language: 'en-US',
        ),
      ],
    ),
  );

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

final class _ImpostorOcrPlatform implements OcrPlatform {
  @override
  bool get isAvailable => true;

  @override
  Future<void> register() async {}

  @override
  Future<Result<OcrPlatformText, AppFailure>> recognize({
    required Uint8List imageBytes,
    required List<String> languages,
    required bool fast,
    required ZfaContext context,
  }) async => const Result.ok(OcrPlatformText(text: '', blocks: []));

  @override
  Future<void> dispose() async {}
}

final class _TestChannelOcrPlatform extends ChannelOcrPlatform {
  const _TestChannelOcrPlatform({required super.envelope});

  @override
  bool get isAvailable => true;

  @override
  Future<void> register() async => registerOcrPlatform(this);

  @override
  Future<void> dispose() async {}
}

Future<void> _verifyReq03() async {
  await resetOcrPlatformForTesting();
  final context = ZfaContext.root();
  final sampleBytes = Uint8List.fromList(const [1, 2, 3]);

  // Initial fallback resolves to UnavailableOcrPlatform.
  final initial = ocrPlatform;
  _expect(
    initial is UnavailableOcrPlatform,
    'initial platform must be UnavailableOcrPlatform',
  );
  _expect(!initial.isAvailable, 'UnavailableOcrPlatform must be unavailable');
  final missingRes = await initial.recognize(
    imageBytes: sampleBytes,
    languages: const ['en-US'],
    fast: false,
    context: context,
  );
  _expect(
    missingRes.errorOrNull?.code == ocrPlatformMissingCode,
    'UnavailableOcrPlatform must return ocrPlatformMissingCode',
  );

  // Token verification rejects classes that implement instead of extending.
  var rejected = false;
  try {
    registerOcrPlatform(_ImpostorOcrPlatform());
  } on ArgumentError {
    rejected = true;
  }
  _expect(rejected, 'registerOcrPlatform must reject token impostors');

  // Register, inspect registry, and test non-matching vs matching release.
  final active = _FakeOcrPlatform(available: true);
  final other = _FakeOcrPlatform(available: false);
  await active.register();
  _expect(
    identical(ocrPlatformRegistry.port, active),
    'ocrPlatformRegistry.port must be active instance',
  );
  _expect(ocrPlatform.isAvailable, 'registered fake must report isAvailable');

  releaseOcrPlatform(other);
  _expect(
    identical(ocrPlatform, active),
    'releaseOcrPlatform(other) must not evict active platform',
  );

  releaseOcrPlatform(active);
  _expect(
    ocrPlatform is UnavailableOcrPlatform,
    'releaseOcrPlatform(active) must revert slot to UnavailableOcrPlatform',
  );

  // Reset restores fresh unavailable state and disposes registered instance.
  await active.register();
  await resetOcrPlatformForTesting();
  _expect(active.disposeCalls == 1, 'reset must dispose registered instance');
  _expect(
    ocrPlatform is UnavailableOcrPlatform,
    'reset must restore UnavailableOcrPlatform',
  );

  print(
    '[PASS] REQ-03: Platform contract, registry, token check, release & '
    'reset verified (idempotent disposeOcrPlatform runs at end)',
  );
}

Future<void> _verifyReq04() async {
  final context = ZfaContext.root();
  final sampleBytes = Uint8List.fromList(const [9, 8, 7]);
  var invokeCount = 0;

  // 1. Valid OcrWire payload via ChannelOcrPlatform.
  final okPlatform = _TestChannelOcrPlatform(
    envelope: PlatformOcrEnvelope(
      invoke: (method, args) {
        invokeCount++;
        _expect(
          method == OcrWire.methodRecognize,
          'expected recognize method name',
        );
        _expect(
          args[OcrWire.keyLanguages] is List<String>,
          'languages arg must be List<String>',
        );
        return <String, Object?>{
          OcrWire.keyText: 'Hello Wire',
          OcrWire.keyLanguage: 'en-US',
          OcrWire.keyBlocks: <Map<Object?, Object?>>[
            <String, Object?>{
              OcrWire.keyText: 'Hello',
              OcrWire.keyConfidence: 1.5, // clamped to 1.0
              OcrWire.keyLanguage: 'en-US',
              OcrWire.keyRect: <String, Object?>{
                OcrWire.keyLeft: 4.9,
                OcrWire.keyTop: 5,
                OcrWire.keyWidth: 40,
                OcrWire.keyHeight: 16,
              },
            },
            <String, Object?>{
              OcrWire.keyText: 'Wire',
              OcrWire.keyConfidence: 0,
            },
          ],
        };
      },
    ),
  );
  final okRes = await okPlatform.recognize(
    imageBytes: sampleBytes,
    languages: const ['en-US'],
    fast: true,
    context: context,
  );
  final text = okRes.valueOrNull!;
  _expect(text.text == 'Hello Wire', 'decoded text mismatch');
  _expect(text.language == 'en-US', 'decoded language mismatch');
  _expect(text.blocks.length == 2, 'decoded block count mismatch');
  _expect(text.blocks.first.confidence == 1.0, 'confidence must clamp to 1.0');
  _expect(text.blocks.first.left == 4, 'left pixel must truncate int');
  _expect(
    text.blocks.last.confidence == 0.0,
    'int confidence must cast double',
  );
  _expect(invokeCount == 1, 'invokeCount should be 1');

  // 2. Malformed payloads return typed malformed_response failure.
  final malformedPayloads = <Object?>[
    'not-a-map',
    <String, Object?>{OcrWire.keyBlocks: const <Object?>[]},
    <String, Object?>{OcrWire.keyText: 'ok', OcrWire.keyBlocks: 'not-a-list'},
    <String, Object?>{
      OcrWire.keyText: 'ok',
      OcrWire.keyBlocks: const ['not-a-map'],
    },
    <String, Object?>{
      OcrWire.keyText: 'ok',
      OcrWire.keyBlocks: const [
        <Object?, Object?>{123: 'bad-key'},
      ],
    },
  ];
  for (final payload in malformedPayloads) {
    final badPlatform = _TestChannelOcrPlatform(
      envelope: PlatformOcrEnvelope(invoke: (_, _) => payload),
    );
    final badRes = await badPlatform.recognize(
      imageBytes: sampleBytes,
      languages: const [],
      fast: false,
      context: context,
    );
    _expect(
      badRes.errorOrNull?.code == 'malformed_response',
      'payload $payload must yield malformed_response',
    );
  }

  // 3. Custom OcrNativeErrorMapper + fallthrough.
  final mappedEnvelope = PlatformOcrEnvelope(
    invoke: (method, _) => <String, Object?>{
      'error': <String, Object?>{
        'code': method == 'known' ? 'engine_busy' : 'vendor_99',
        'message': 'native message',
      },
    },
    mapNativeError: (code, message) => code == 'engine_busy'
        ? AppFailure.network(message: message, code: code)
        : null,
  );
  final knownErr = await mappedEnvelope.call(
    'known',
    const {},
    context: context,
  );
  _expect(
    knownErr.errorOrNull is NetworkFailure &&
        knownErr.errorOrNull?.code == 'engine_busy',
    'custom mapper must produce NetworkFailure for engine_busy',
  );
  final unknownErr = await mappedEnvelope.call(
    'unknown',
    const {},
    context: context,
  );
  _expect(
    unknownErr.errorOrNull is UnexpectedFailure &&
        unknownErr.errorOrNull?.code == 'vendor_99',
    'null mapper return must fall through to UnexpectedFailure preserving code',
  );

  // 4. Pre-cancelled ZfaContext never invokes OcrChannelInvoke.
  var cancelledCalls = 0;
  final cancelEnvelope = PlatformOcrEnvelope(
    invoke: (_, _) {
      cancelledCalls++;
      return const <String, Object?>{};
    },
  );
  final cancellation = CancellationToken()..cancel('already cancelled');
  final cancelledCtx = ZfaContext.root(cancellation: cancellation);
  final cancelRes = await cancelEnvelope.call(
    OcrWire.methodRecognize,
    const {},
    context: cancelledCtx,
  );
  _expect(
    cancelRes.errorOrNull is CancelledFailure && cancelledCalls == 0,
    'pre-cancelled context must short-circuit without invoking channel',
  );

  // 5. Overrun timeout completes exactly once with TimeoutFailure; late
  // completion must not raise an unhandled async exception.
  final lateCompleter = Completer<Object?>();
  final timeoutEnvelope = PlatformOcrEnvelope(
    timeout: const Duration(milliseconds: 25),
    invoke: (_, _) => lateCompleter.future,
  );
  final timeoutRes = await timeoutEnvelope.call(
    OcrWire.methodRecognize,
    const {},
    context: context,
  );
  _expect(
    timeoutRes.errorOrNull is TimeoutFailure,
    'slow invoke must produce TimeoutFailure',
  );
  lateCompleter.complete(<String, Object?>{OcrWire.keyText: 'too late'});
  await Future<void>.delayed(const Duration(milliseconds: 20));

  print(
    '[PASS] REQ-04: ChannelOcrPlatform, PlatformOcrEnvelope, OcrWire, '
    'custom error mapper, cancel short-circuit & timeout race verified',
  );
}

Future<void> main() async {
  await _verifyReq03();
  await _verifyReq04();
  // Verify disposeOcrPlatform is idempotent and closes the registry cleanly.
  final toDispose = _FakeOcrPlatform();
  await toDispose.register();
  await disposeOcrPlatform();
  await disposeOcrPlatform();
  _expect(
    toDispose.disposeCalls == 1,
    'disposeOcrPlatform called twice must be idempotent',
  );
  print('ALL CHECKS PASSED');
}
