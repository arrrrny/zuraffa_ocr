// OcrModule lifecycle tests: the module owns the service and the registry slot.
import 'dart:typed_data';

import 'package:image/image.dart' as img;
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
  }) async => Result.ok(const OcrPlatformText(text: 'native text', blocks: []));

  @override
  Future<void> dispose() async {
    if (_released) return;
    _released = true;
    disposed++;
  }
}

OcrRequest _request() => OcrRequest(
  imageBytes: Uint8List.fromList(img.encodePng(img.Image(width: 4, height: 3))),
  languages: const ['en-US'],
  fast: false,
);

void main() {
  late ZfaContext context;

  setUp(() {
    context = ZfaContext.root();
  });

  tearDown(resetOcrPlatformForTesting);

  group('OcrModule', () {
    test('without a platform the registry placeholder answers typed', () async {
      final module = OcrModule();
      final started = await module.start(context);

      expect(started.isOk, isTrue);
      final result = await module.service!.supported(context);
      expect(result.errorOrNull?.code, ocrPlatformMissingCode);
    });

    test('an injected platform is bound and torn down on stop', () async {
      final platform = _RecordingPlatform();
      final module = OcrModule(platform: platform);
      await module.start(context);

      final result = await module.service!.recognize(
        _request(),
        context: context,
      );
      expect(result.valueOrNull?.text, 'native text');

      await module.stop();
      expect(module.service, isNull);
      expect(platform.disposed, 1);
    });

    test('stop is idempotent', () async {
      final platform = _RecordingPlatform();
      final module = OcrModule(platform: platform);
      await module.start(context);

      await module.stop();
      await module.stop();

      expect(platform.disposed, 1);
    });

    test('a registry platform is reset by stop', () async {
      final platform = _RecordingPlatform();
      registerOcrPlatform(platform);
      final module = OcrModule();
      await module.start(context);

      await module.stop();

      expect(platform.disposed, 1);
      expect(ocrPlatform, isNot(same(platform)));
    });

    test('a second start keeps the running service', () async {
      final module = OcrModule(platform: _RecordingPlatform());
      await module.start(context);
      final first = module.service;

      await module.start(context);

      expect(identical(module.service, first), isTrue);
    });
  });
}
