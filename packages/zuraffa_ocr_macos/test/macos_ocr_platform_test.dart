// macOS Vision adapter contract tests over a fake injected channel.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_macos/zuraffa_ocr_macos.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

void main() {
  late ZfaContext context;

  setUp(() {
    context = ZfaContext.root();
  });

  tearDown(resetOcrPlatformForTesting);

  group('MacosOcrPlatform', () {
    test('isAvailable reflects the host OS', () {
      final platform = MacosOcrPlatform(
        channel: MacosOcrChannel(invoke: (_, _) async => null),
      );

      expect(platform.isAvailable, Platform.isMacOS);
    });

    test('recognize decodes the Vision payload', () async {
      final platform = MacosOcrPlatform(
        channel: MacosOcrChannel(
          invoke: (method, args) async {
            expect(method, OcrWire.methodRecognize);
            expect(args[OcrWire.keyImageBytes], isA<Uint8List>());
            return {
              'text': 'merhaba',
              'language': 'tr-TR',
              'blocks': [
                {
                  'text': 'merhaba',
                  'confidence': 0.97,
                  'rect': {'left': 10, 'top': 20, 'width': 30, 'height': 40},
                },
              ],
            };
          },
        ),
      );

      final result = await platform.recognize(
        imageBytes: Uint8List.fromList([1, 2, 3]),
        languages: const ['tr-TR'],
        fast: true,
        context: context,
      );

      final text = result.valueOrNull!;
      expect(text.text, 'merhaba');
      expect(text.language, 'tr-TR');
      expect(text.blocks.single.left, 10);
      expect(text.blocks.single.height, 40);
    });

    test('a Vision no-text answer is a typed not-found', () async {
      final platform = MacosOcrPlatform(
        channel: MacosOcrChannel(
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

      expect(
        result.errorOrNull,
        isA<NotFoundFailure>().having((f) => f.code, 'code', 'vision_no_text'),
      );
    });

    test('a Vision request failure keeps the native code', () async {
      final platform = MacosOcrPlatform(
        channel: MacosOcrChannel(
          invoke: (_, _) async => {
            'error': {
              'code': 'vision_request_failed',
              'message': 'request failed',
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

      expect(result.errorOrNull?.code, 'vision_request_failed');
    });

    test('api_unavailable stays retryable', () async {
      final platform = MacosOcrPlatform(
        channel: MacosOcrChannel(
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

      expect(result.errorOrNull?.code, 'api_unavailable');
      expect(result.errorOrNull?.isRetryable, isTrue);
    });

    test('timeout surfaces as the typed timeout failure', () async {
      final platform = MacosOcrPlatform(
        channel: MacosOcrChannel(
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
      final platform = MacosOcrPlatform(
        channel: MacosOcrChannel(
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
      final platform = MacosOcrPlatform(
        channel: MacosOcrChannel(invoke: (_, _) async => null),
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
      final platform = createMacosOcrPlatform(
        channel: MacosOcrChannel(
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
      final platform = createMacosOcrPlatform();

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
        createMacosOcrPlatform().envelope.timeout,
        const Duration(seconds: 30),
      );
    });
  });
}
