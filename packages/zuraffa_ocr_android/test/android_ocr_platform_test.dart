// Android ML Kit adapter contract tests over a fake injected channel.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_android/zuraffa_ocr_android.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

void main() {
  late ZfaContext context;

  setUp(() {
    context = ZfaContext.root();
  });

  tearDown(resetOcrPlatformForTesting);

  group('AndroidOcrPlatform', () {
    test('isAvailable reflects the host OS', () {
      final platform = AndroidOcrPlatform(
        channel: AndroidOcrChannel(invoke: (_, _) async => null),
      );

      expect(platform.isAvailable, Platform.isAndroid);
    });

    test('recognize decodes the ML Kit payload', () async {
      final platform = AndroidOcrPlatform(
        channel: AndroidOcrChannel(
          invoke: (method, args) async {
            expect(method, OcrWire.methodRecognize);
            expect(args[OcrWire.keyFast], isTrue);
            return {
              'text': 'merhaba dünya',
              'blocks': [
                {
                  'text': 'merhaba',
                  'confidence': 0.8,
                  'rect': {'left': 1, 'top': 2, 'width': 3, 'height': 4},
                },
              ],
            };
          },
        ),
      );

      final result = await platform.recognize(
        imageBytes: Uint8List.fromList([1, 2, 3]),
        languages: const [],
        fast: true,
        context: context,
      );

      expect(result.valueOrNull?.text, 'merhaba dünya');
      expect(result.valueOrNull?.blocks.single.top, 2);
    });

    test('an ML Kit no-text answer is a typed not-found', () async {
      final platform = AndroidOcrPlatform(
        channel: AndroidOcrChannel(
          invoke: (_, _) async => {
            'error': {'code': 'mlkit_no_text', 'message': 'no text found'},
          },
        ),
      );

      final result = await platform.recognize(
        imageBytes: Uint8List(0),
        languages: const [],
        fast: false,
        context: context,
      );

      expect(
        result.errorOrNull,
        isA<NotFoundFailure>().having((f) => f.code, 'code', 'mlkit_no_text'),
      );
    });

    test('a missing ML Kit model stays retryable', () async {
      final platform = AndroidOcrPlatform(
        channel: AndroidOcrChannel(
          invoke: (_, _) async => {
            'error': {
              'code': 'mlkit_model_missing',
              'message': 'model not downloaded',
            },
          },
        ),
      );

      final result = await platform.recognize(
        imageBytes: Uint8List(0),
        languages: const [],
        fast: false,
        context: context,
      );

      expect(result.errorOrNull?.code, 'mlkit_model_missing');
      expect(result.errorOrNull?.isRetryable, isTrue);
    });

    test('timeout surfaces as the typed timeout failure', () async {
      final platform = AndroidOcrPlatform(
        channel: AndroidOcrChannel(
          invoke: (_, _) => Completer<Map<String, Object?>>().future,
          timeout: const Duration(milliseconds: 20),
        ),
      );

      final result = await platform.recognize(
        imageBytes: Uint8List(0),
        languages: const [],
        fast: false,
        context: context,
      );

      expect(result.errorOrNull, isA<TimeoutFailure>());
    });

    test('a cancelled context never reaches the channel', () async {
      final cancellation = CancellationToken();
      final cancelled = ZfaContext.root(cancellation: cancellation);
      cancellation.cancel('stop');
      var invoked = false;
      final platform = AndroidOcrPlatform(
        channel: AndroidOcrChannel(
          invoke: (_, _) async {
            invoked = true;
            return null;
          },
        ),
      );

      final result = await platform.recognize(
        imageBytes: Uint8List(0),
        languages: const [],
        fast: false,
        context: cancelled,
      );

      expect(invoked, isFalse);
      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('registerWith binds the registry and dispose is idempotent', () async {
      final platform = AndroidOcrPlatform(
        channel: AndroidOcrChannel(invoke: (_, _) async => null),
      );
      await platform.register();

      expect(identical(ocrPlatform, platform), isTrue);

      await platform.dispose();
      await platform.dispose();
      expect(platform.isDisposed, isTrue);
      expect(
        ocrPlatform,
        isNot(same(platform)),
        reason: 'a disposed adapter must not keep answering as the port',
      );
    });

    test('an injected timeout bounds an injected channel', () async {
      final platform = createAndroidOcrPlatform(
        channel: AndroidOcrChannel(
          invoke: (_, _) => Completer<Map<String, Object?>>().future,
        ),
        timeout: const Duration(milliseconds: 20),
      );

      final result = await platform.recognize(
        imageBytes: Uint8List(0),
        languages: const [],
        fast: false,
        context: context,
      );

      expect(result.errorOrNull, isA<TimeoutFailure>());
    });

    test('without a wired channel registration stays safe and typed', () async {
      final platform = createAndroidOcrPlatform();

      final result = await platform.recognize(
        imageBytes: Uint8List(0),
        languages: const [],
        fast: false,
        context: context,
      );

      expect(result.errorOrNull?.code, 'channel_not_wired');
    });

    test('the unwired channel carries the 30 second default timeout', () {
      expect(
        createAndroidOcrPlatform().envelope.timeout,
        const Duration(seconds: 30),
      );
    });
  });
}
