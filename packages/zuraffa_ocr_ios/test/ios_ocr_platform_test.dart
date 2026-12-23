// iOS Vision adapter contract tests over a fake injected channel.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_ios/zuraffa_ocr_ios.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

void main() {
  late ZfaContext context;

  setUp(() {
    context = ZfaContext.root();
  });

  tearDown(resetOcrPlatformForTesting);

  group('IosOcrPlatform', () {
    test('isAvailable reflects the host OS', () {
      final platform = IosOcrPlatform(
        channel: IosOcrChannel(invoke: (_, _) async => null),
      );

      expect(platform.isAvailable, Platform.isIOS);
    });

    test('recognize decodes the Vision payload', () async {
      final platform = IosOcrPlatform(
        channel: IosOcrChannel(
          invoke: (method, args) async {
            expect(method, OcrWire.methodRecognize);
            expect(args[OcrWire.keyLanguages], ['en-US']);
            return {
              'text': 'hello',
              'blocks': [
                {
                  'text': 'hello',
                  'confidence': 0.9,
                  'rect': {'left': 5, 'top': 6, 'width': 7, 'height': 8},
                },
              ],
            };
          },
        ),
      );

      final result = await platform.recognize(
        imageBytes: Uint8List.fromList([1, 2, 3]),
        languages: const ['en-US'],
        fast: false,
        context: context,
      );

      expect(result.valueOrNull?.text, 'hello');
      expect(result.valueOrNull?.blocks.single.width, 7);
    });

    test('a Vision no-text answer is a typed not-found', () async {
      final platform = IosOcrPlatform(
        channel: IosOcrChannel(
          invoke: (_, _) async => {
            'error': {'code': 'vision_no_text', 'message': 'no text found'},
          },
        ),
      );

      final result = await platform.recognize(
        imageBytes: Uint8List(0),
        languages: const [],
        fast: false,
        context: context,
      );

      expect(result.errorOrNull, isA<NotFoundFailure>());
    });

    test('api_unavailable stays retryable', () async {
      final platform = IosOcrPlatform(
        channel: IosOcrChannel(
          invoke: (_, _) async => {
            'error': {'code': 'api_unavailable', 'message': 'ocr service down'},
          },
        ),
      );

      final result = await platform.recognize(
        imageBytes: Uint8List(0),
        languages: const [],
        fast: false,
        context: context,
      );

      expect(result.errorOrNull?.isRetryable, isTrue);
    });

    test('a cancelled context never reaches the channel', () async {
      final cancellation = CancellationToken();
      final cancelled = ZfaContext.root(cancellation: cancellation);
      cancellation.cancel('stop');
      var invoked = false;
      final platform = IosOcrPlatform(
        channel: IosOcrChannel(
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
      final platform = IosOcrPlatform(
        channel: IosOcrChannel(invoke: (_, _) async => null),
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
      final platform = createIosOcrPlatform(
        channel: IosOcrChannel(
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
      final platform = createIosOcrPlatform();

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
        createIosOcrPlatform().envelope.timeout,
        const Duration(seconds: 30),
      );
    });
  });
}
