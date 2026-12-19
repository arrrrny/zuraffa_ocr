// PlatformOcrPort tests: the domain-to-platform bridge and its ownership rules.
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr/zuraffa_ocr.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

class _RecordingPlatform extends OcrPlatform {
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
  }) async => Result.ok(
    OcrPlatformText(
      text: 'native text',
      blocks: const [
        OcrPlatformTextBlock(
          text: 'native',
          confidence: 0.5,
          left: 1,
          top: 2,
          width: 3,
          height: 4,
          language: 'en-US',
        ),
      ],
      language: 'en-US',
    ),
  );

  @override
  Future<void> dispose() async {
    if (_released) return;
    _released = true;
    disposed++;
  }
}

OcrRequest _request() => OcrRequest(
  imageBytes: Uint8List.fromList(const [1, 2, 3]),
  languages: const ['en-US'],
  fast: false,
);

void main() {
  late ZfaContext context;

  setUp(() {
    context = ZfaContext.root();
  });

  group('PlatformOcrPort', () {
    test('decodes the platform text into the domain', () async {
      final port = PlatformOcrPort(platform: _RecordingPlatform());

      final result = await port.recognize(_request(), context);

      final ocr = result.valueOrNull!;
      expect(ocr.text, 'native text');
      expect(ocr.language, 'en-US');
      expect(ocr.blocks.single.language, 'en-US');
    });

    test('an unavailable platform answers platform_missing_plugin', () async {
      final port = PlatformOcrPort(platform: const UnavailableOcrPlatform());

      final result = await port.isSupported(context);

      expect(result.errorOrNull?.code, ocrPlatformMissingCode);
    });

    test('an owned platform is disposed with the port', () async {
      final platform = _RecordingPlatform();
      final port = PlatformOcrPort(platform: platform, ownsPlatform: true);

      await port.dispose();

      expect(platform.disposed, 1);
    });

    test('an injected platform is not disposed by the port', () async {
      final platform = _RecordingPlatform();
      final port = PlatformOcrPort(platform: platform);

      await port.dispose();

      expect(platform.disposed, 0);
    });
  });

  group('UnwiredOcrPort', () {
    test('every operation surfaces the typed port_not_wired failure', () async {
      const port = UnwiredOcrPort();

      final supported = await port.isSupported(context);
      final recognized = await port.recognize(_request(), context);

      expect(supported.errorOrNull?.code, 'port_not_wired');
      expect(recognized.errorOrNull?.code, 'port_not_wired');
    });
  });
}
