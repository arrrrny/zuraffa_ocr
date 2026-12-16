// Envelope, wire and registry contract tests for the v8 platform interface.
import 'dart:async';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_platform/zuraffa_ocr_platform.dart';

void main() {
  late ZfaContext context;

  setUp(() {
    context = ZfaContext.root();
  });

  group('PlatformOcrEnvelope', () {
    test('decodes success payloads', () async {
      final envelope = PlatformOcrEnvelope(
        invoke: (_, _) async => {'supported': true},
      );

      final result = await envelope.call(
        'isSupported',
        const {},
        context: context,
      );

      expect(result.valueOrNull, {'supported': true});
    });

    test('native error payloads surface through the taxonomy', () async {
      final envelope = PlatformOcrEnvelope(
        invoke: (_, _) async => {
          'error': {'code': 'not_supported', 'message': 'no engine'},
        },
        mapNativeError: (code, message) =>
            AppFailure.timeout(message: message, code: code),
      );

      final result = await envelope.call(
        'isSupported',
        const {},
        context: context,
      );

      expect(
        result.errorOrNull,
        isA<TimeoutFailure>().having((f) => f.code, 'code', 'not_supported'),
      );
    });

    test(
      'unmapped native codes fall through to an unexpected failure',
      () async {
        final envelope = PlatformOcrEnvelope(
          invoke: (_, _) async => {
            'error': {'code': 'weird', 'message': 'unexpected'},
          },
        );

        final result = await envelope.call(
          'isSupported',
          const {},
          context: context,
        );

        expect(
          result.errorOrNull,
          isA<UnexpectedFailure>().having((f) => f.code, 'code', 'weird'),
        );
      },
    );

    test('a past-timeout call surfaces as the typed timeout failure', () async {
      final envelope = PlatformOcrEnvelope(
        invoke: (_, _) => Completer<Map<String, Object?>>().future,
        timeout: const Duration(milliseconds: 20),
      );

      final result = await envelope.call(
        'isSupported',
        const {},
        context: context,
      );

      expect(result.errorOrNull, isA<TimeoutFailure>());
    });

    test('non-map payloads surface as malformed_response', () async {
      final envelope = PlatformOcrEnvelope(invoke: (_, _) async => [1, 2, 3]);

      final result = await envelope.call('batch', const {}, context: context);

      expect(result.errorOrNull?.code, 'malformed_response');
    });

    test(
      'thrown transport failures are normalized to a typed failure',
      () async {
        final envelope = PlatformOcrEnvelope(
          invoke: (_, _) => throw StateError('boom'),
        );

        final result = await envelope.call(
          'isSupported',
          const {},
          context: context,
        );

        expect(result.errorOrNull, isA<UnexpectedFailure>());
      },
    );

    test('an already-typed failure passes through unchanged', () async {
      final envelope = PlatformOcrEnvelope(
        invoke: (_, _) => throw AppFailure.cancelled(message: 'stop'),
      );

      final result = await envelope.call(
        'isSupported',
        const {},
        context: context,
      );

      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('a cancelled context never reaches the platform', () async {
      final cancellation = CancellationToken();
      final cancelled = ZfaContext.root(cancellation: cancellation);
      cancellation.cancel('operator cancelled');
      var invoked = false;
      final envelope = PlatformOcrEnvelope(
        invoke: (_, _) async {
          invoked = true;
          return {'supported': true};
        },
      );

      final result = await envelope.call(
        'isSupported',
        const {},
        context: cancelled,
      );

      expect(invoked, isFalse);
      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('a value arriving after cancellation is discarded', () async {
      final cancellation = CancellationToken();
      final live = ZfaContext.root(cancellation: cancellation);
      final pending = Completer<Map<String, Object?>>();
      final envelope = PlatformOcrEnvelope(invoke: (_, _) => pending.future);

      final call = envelope.call('isSupported', const {}, context: live);
      cancellation.cancel('operator cancelled');
      pending.complete({'supported': true});

      final result = await call;
      expect(result.errorOrNull, isA<CancelledFailure>());
    });
  });

  group('OcrWire', () {
    test('encodes the request fields the native side reads', () {
      final args = OcrWire.requestArgs(
        imageBytes: Uint8List.fromList([1, 2, 3]),
        languages: const ['en-US', 'tr-TR'],
        fast: true,
      );

      expect(args[OcrWire.keyImageBytes], isA<Uint8List>());
      expect(args[OcrWire.keyLanguages], ['en-US', 'tr-TR']);
      expect(args[OcrWire.keyFast], isTrue);
    });

    test('decodes a full text payload into blocks', () {
      final decoded = OcrWire.decodeText({
        'text': 'hello world',
        'language': 'en-US',
        'blocks': [
          {
            'text': 'hello',
            'confidence': 0.98,
            'rect': {'left': 1, 'top': 2, 'width': 30, 'height': 10},
            'language': 'en-US',
          },
          {'text': 'world', 'confidence': 2.5},
        ],
      });

      final text = decoded.valueOrNull!;
      expect(text.text, 'hello world');
      expect(text.language, 'en-US');
      expect(text.blocks, hasLength(2));
      expect(text.blocks.first.left, 1);
      expect(text.blocks.first.width, 30);
      expect(text.blocks.last.confidence, 1.0, reason: 'confidence clamps');
    });

    test('a payload without text is a malformed_response failure', () {
      final decoded = OcrWire.decodeText({'blocks': <Object?>[]});

      expect(decoded.errorOrNull?.code, 'malformed_response');
    });

    test('a block without text is a malformed_response failure', () {
      final decoded = OcrWire.decodeText({
        'text': 'x',
        'blocks': [
          {'confidence': 0.5},
        ],
      });

      expect(decoded.errorOrNull?.code, 'malformed_response');
    });

    test(
      'a block map with non-string keys is a malformed_response failure',
      () {
        final decoded = OcrWire.decodeText({
          'text': 'x',
          'blocks': [
            {1: 'nope'},
          ],
        });

        expect(decoded.errorOrNull?.code, 'malformed_response');
      },
    );

    test('a rect map with non-string keys decodes as an absent rect', () {
      final decoded = OcrWire.decodeText({
        'text': 'x',
        'blocks': [
          {
            'text': 'x',
            'rect': {1: 2},
          },
        ],
      });

      expect(decoded.valueOrNull?.blocks.single.left, 0);
      expect(decoded.valueOrNull?.blocks.single.width, 0);
    });
  });

  group('OcrPlatformRegistry', () {
    tearDown(resetOcrPlatformForTesting);

    test('defaults to an unavailable platform that answers typed', () async {
      await resetOcrPlatformForTesting();

      expect(ocrPlatform.isAvailable, isFalse);
      final result = await ocrPlatform.recognize(
        imageBytes: Uint8List(0),
        languages: const [],
        fast: false,
        context: context,
      );
      expect(result.errorOrNull?.code, 'platform_missing_plugin');
    });

    test('register binds the port and reset disposes and forgets it', () async {
      final platform = _RecordingPlatform();
      registerOcrPlatform(platform);

      expect(identical(ocrPlatform, platform), isTrue);

      await resetOcrPlatformForTesting();

      expect(platform.disposed, 1);
      expect(ocrPlatform, isNot(same(platform)));
      expect(ocrPlatform.isAvailable, isFalse);
    });

    test('reset disposes the registered port exactly once', () async {
      final platform = _RecordingPlatform();
      registerOcrPlatform(platform);

      await resetOcrPlatformForTesting();
      await resetOcrPlatformForTesting();

      expect(platform.disposed, 1);
    });

    test(
      'release detaches the registered port without a second dispose',
      () async {
        final platform = _RecordingPlatform();
        registerOcrPlatform(platform);

        releaseOcrPlatform(platform);

        expect(ocrPlatform, isNot(same(platform)));
        expect(platform.disposed, 0, reason: 'release never disposes');
      },
    );

    test(
      'release leaves a platform the registry does not hold alone',
      () async {
        final platform = _RecordingPlatform();

        releaseOcrPlatform(platform);

        expect(platform.disposed, 0);
      },
    );
  });
}

class _RecordingPlatform implements OcrPlatform {
  int disposed = 0;
  bool _released = false;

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
  }) async =>
      Result.ok(OcrPlatformText(text: '', blocks: const [], language: null));

  @override
  Future<void> dispose() async {
    if (_released) return;
    _released = true;
    disposed++;
  }
}
