import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_ios/zuraffa_ocr_ios.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

void _expect(bool condition, String message) {
  if (!condition) {
    throw StateError('Assertion failed: $message');
  }
}

Future<void> main() async {
  await resetOcrPlatformForTesting();
  final context = ZfaContext.root();
  final bytes = Uint8List.fromList(const [1, 2, 3, 4]);

  // 1. Default no-channel platform returns channel_not_wired.
  final unwired = createIosOcrPlatform();
  _expect(
    unwired.isAvailable == Platform.isIOS,
    'IosOcrPlatform.isAvailable must match Platform.isIOS',
  );
  final unwiredRes = await unwired.recognize(
    imageBytes: bytes,
    languages: const ['en-US'],
    fast: false,
    context: context,
  );
  _expect(
    unwiredRes.errorOrNull?.code == 'channel_not_wired',
    'no-channel createIosOcrPlatform must fail with channel_not_wired',
  );

  // 2. Apple Vision error taxonomy mapping preserves code & failure subtype.
  final taxonomyCases = <String, bool Function(AppFailure)>{
    'user_cancelled': (f) => f is CancelledFailure,
    'timeout': (f) => f is TimeoutFailure,
    'permission_denied': (f) => f is PolicyDeniedFailure,
    'unauthenticated': (f) => f is UnauthenticatedFailure,
    'api_unavailable': (f) => f is NetworkFailure,
    'vision_no_text': (f) => f is NotFoundFailure,
    'vision_unknown_17': (f) => f is UnexpectedFailure,
  };
  for (final entry in taxonomyCases.entries) {
    final failure = IosOcrChannel.mapVisionError(entry.key, 'err:${entry.key}');
    _expect(failure != null, 'mapVisionError returned null for ${entry.key}');
    _expect(
      entry.value(failure!) && failure.code == entry.key,
      'unexpected mapping for ${entry.key}: ${failure.runtimeType} (${failure.code})',
    );
  }

  // 3. Injected channel returns scripted Apple Vision payload.
  final channel = IosOcrChannel(
    invoke: (method, args) {
      _expect(method == OcrWire.methodRecognize, 'expected recognize');
      return <String, Object?>{
        OcrWire.keyText: 'iOS Vision Scan',
        OcrWire.keyLanguage: 'en-US',
        OcrWire.keyBlocks: <Map<String, Object?>>[
          <String, Object?>{
            OcrWire.keyText: 'iOS Vision Scan',
            OcrWire.keyConfidence: 0.99,
            OcrWire.keyRect: <String, Object?>{
              OcrWire.keyLeft: 10,
              OcrWire.keyTop: 14,
              OcrWire.keyWidth: 220,
              OcrWire.keyHeight: 30,
            },
          },
        ],
      };
    },
  );
  final okPlatform = createIosOcrPlatform(channel: channel);
  final okRes = await okPlatform.recognize(
    imageBytes: bytes,
    languages: const ['en-US'],
    fast: false,
    context: context,
  );
  _expect(
    okRes.valueOrNull?.text == 'iOS Vision Scan' &&
        okRes.valueOrNull?.blocks.length == 1,
    'scripted Apple Vision payload mismatch',
  );

  // 4. Timeout override preserves channel.invoke.
  final slowCompleter = Completer<Object?>();
  var preservedInvoked = false;
  final slowChannel = IosOcrChannel(
    invoke: (_, _) {
      preservedInvoked = true;
      return slowCompleter.future;
    },
  );
  final timedPlatform = createIosOcrPlatform(
    channel: slowChannel,
    timeout: const Duration(milliseconds: 25),
  );
  final timeoutRes = await timedPlatform.recognize(
    imageBytes: bytes,
    languages: const [],
    fast: false,
    context: context,
  );
  _expect(
    preservedInvoked && timeoutRes.errorOrNull is TimeoutFailure,
    'timeout override must preserve channel.invoke and enforce new timeout',
  );
  slowCompleter.complete(<String, Object?>{OcrWire.keyText: 'late'});
  await Future<void>.delayed(const Duration(milliseconds: 20));

  // 5. registerWith + idempotent dispose releases registry slot once.
  await registerWith(channel: channel);
  final registered = ocrPlatform;
  _expect(
    registered is IosOcrPlatform && !registered.isDisposed,
    'registerWith must register IosOcrPlatform',
  );
  await registered.dispose();
  await registered.dispose();
  _expect(
    (registered as IosOcrPlatform).isDisposed,
    'isDisposed must be true after dispose',
  );
  _expect(
    ocrPlatform is UnavailableOcrPlatform,
    'dispose must release registry slot',
  );
  await resetOcrPlatformForTesting();

  print(
    '[PASS] REQ-06: IosOcrChannel, IosOcrPlatform, createIosOcrPlatform & '
    'registerWith verified offline',
  );
  print('ALL CHECKS PASSED');
}
