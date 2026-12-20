// OcrPlatform contract tests: the registry lifecycle and the token guard.
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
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
  }) async => Result.ok(OcrPlatformText(text: 'recording', blocks: const []));

  @override
  Future<void> dispose() async {
    if (_released) return;
    _released = true;
    disposed++;
  }
}

class _ForeignPlatform implements OcrPlatform {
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
  }) async => Result.ok(OcrPlatformText(text: 'foreign', blocks: const []));

  @override
  Future<void> dispose() async {}
}

void main() {
  late ZfaContext context;

  setUp(() {
    context = ZfaContext.root();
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

  group('OcrPlatform.verifyToken', () {
    tearDown(resetOcrPlatformForTesting);

    test('accepts an implementation that extends the interface', () {
      expect(
        () => OcrPlatform.verifyToken(_RecordingPlatform()),
        returnsNormally,
      );
    });

    test('rejects a foreign class that only implements the shape', () {
      final foreign = _ForeignPlatform();

      expect(
        () => OcrPlatform.verifyToken(foreign),
        throwsArgumentError,
        reason: 'the reject path must be the documented ArgumentError',
      );
      expect(() => registerOcrPlatform(foreign), throwsArgumentError);
      expect(ocrPlatform, isNot(same(foreign)));
    });
  });
}
