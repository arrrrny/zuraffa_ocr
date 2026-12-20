// ChannelOcrPlatform tests: the shared half every OS adapter reuses.
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

class _Channel extends ChannelOcrPlatform {
  const _Channel({required super.envelope});

  @override
  bool get isAvailable => true;

  @override
  Future<void> register() async => registerOcrPlatform(this);

  @override
  Future<void> dispose() async {
    if (identical(ocrPlatform, this)) releaseOcrPlatform(this);
  }
}

void main() {
  late ZfaContext context;

  setUp(() {
    context = ZfaContext.root();
  });

  tearDown(resetOcrPlatformForTesting);

  group('ChannelOcrPlatform', () {
    test(
      'recognize decodes the envelope payload into the typed text',
      () async {
        final channel = _Channel(
          envelope: PlatformOcrEnvelope(
            invoke: (method, args) async {
              expect(method, OcrWire.methodRecognize);
              expect(args[OcrWire.keyFast], isTrue);
              return {
                'text': 'shared text',
                'blocks': [
                  {
                    'text': 'shared',
                    'confidence': 0.75,
                    'rect': {'left': 1, 'top': 2, 'width': 3, 'height': 4},
                  },
                ],
              };
            },
          ),
        );

        final result = await channel.recognize(
          imageBytes: Uint8List.fromList([1, 2, 3]),
          languages: const ['en-US'],
          fast: true,
          context: context,
        );

        expect(result.valueOrNull?.text, 'shared text');
        expect(result.valueOrNull?.blocks.single.width, 3);
      },
    );

    test('a cancelled context never reaches the transport', () async {
      final cancellation = CancellationToken();
      cancellation.cancel('stop');
      final cancelled = ZfaContext.root(cancellation: cancellation);
      var invoked = false;
      final channel = _Channel(
        envelope: PlatformOcrEnvelope(
          invoke: (_, _) async {
            invoked = true;
            return null;
          },
        ),
      );

      final result = await channel.recognize(
        imageBytes: Uint8List(0),
        languages: const [],
        fast: false,
        context: cancelled,
      );

      expect(invoked, isFalse);
      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('register binds the implementation into the registry', () async {
      final channel = _Channel(
        envelope: PlatformOcrEnvelope(invoke: (_, _) async => null),
      );

      await channel.register();

      expect(identical(ocrPlatform, channel), isTrue);
    });
  });
}
