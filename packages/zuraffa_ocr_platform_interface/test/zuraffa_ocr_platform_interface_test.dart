// Public surface and contract-token tests for the platform interface barrel.
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

class _FakePlatform extends OcrPlatform {
  _FakePlatform({this.available = true});

  final bool available;
  int disposed = 0;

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
  }) async {
    final abort = context.abortFailure;
    if (abort != null) return Result.err(abort);
    return Result.ok(OcrPlatformText(text: 'conformance', blocks: const []));
  }

  @override
  Future<void> dispose() async {
    disposed++;
    if (identical(ocrPlatform, this)) releaseOcrPlatform(this);
  }
}

void main() {
  tearDown(resetOcrPlatformForTesting);

  group('public surface', () {
    test(
      'the barrel exports the contract, the wire names and the registry',
      () {
        expect(OcrWire.methodRecognize, 'recognize');
        expect(OcrWire.keyImageBytes, 'imageBytes');
        expect(ocrPlatformMissingCode, 'platform_missing_plugin');
        expect(const UnavailableOcrPlatform().isAvailable, isFalse);
        expect(ocrPlatform, isA<OcrPlatform>());
      },
    );
  });

  group('OcrPlatform.verifyToken', () {
    test('accepts an implementation that extends the interface', () {
      expect(() => OcrPlatform.verifyToken(_FakePlatform()), returnsNormally);
    });

    test('an unavailable implementation reports itself unavailable', () {
      expect(_FakePlatform(available: false).isAvailable, isFalse);
    });

    test('the registry binds a verified implementation', () {
      final platform = _FakePlatform();

      registerOcrPlatform(platform);

      expect(identical(ocrPlatform, platform), isTrue);
    });

    test('a released platform stops answering as the port', () async {
      final platform = _FakePlatform();
      registerOcrPlatform(platform);

      releaseOcrPlatform(platform);

      expect(identical(ocrPlatform, platform), isFalse);
      expect(ocrPlatform, isA<UnavailableOcrPlatform>());
    });

    test('a cancelled context is a typed failure at the platform', () async {
      final cancellation = CancellationToken();
      cancellation.cancel('stop');
      final context = ZfaContext.root(cancellation: cancellation);

      final result = await _FakePlatform().recognize(
        imageBytes: Uint8List(0),
        languages: const [],
        fast: false,
        context: context,
      );

      expect(result.errorOrNull, isA<CancelledFailure>());
    });
  });
}
