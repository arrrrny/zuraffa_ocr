// The shared platform conformance suite over the OCR module and adapter
// (zuraffa_core#362): registerWith binds a port, a cancelled context stays a
// typed failure, the taxonomy classifies native errors, and stop() leaks
// nothing.
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr/zuraffa_ocr.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

class _ConformancePlatform extends OcrPlatform {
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
  }) async {
    final abort = context.abortFailure;
    if (abort != null) return Result.err(abort);
    return Result.ok(OcrPlatformText(text: 'conformance', blocks: const []));
  }

  @override
  Future<void> dispose() async {
    if (_released) return;
    _released = true;
    disposed++;
  }
}

class _ConformanceSubject implements ZfaPlatformConformanceSubject {
  _ConformancePlatform? _platform;
  OcrModule? _module;

  _ConformancePlatform get platform => _platform ??= _ConformancePlatform();

  OcrModule get _appModule => _module ??= OcrModule(platform: platform);

  @override
  String get name => 'zuraffa_ocr';

  @override
  ZfaModule get module => _appModule;

  @override
  ZfaContext liveContext() => ZfaContext.root();

  @override
  ZfaContext cancelledContext() {
    final cancellation = CancellationToken();
    cancellation.cancel('conformance');
    return ZfaContext.root(cancellation: cancellation);
  }

  @override
  Future<Result<Object?, AppFailure>> invoke(ZfaContext context) async {
    final started = await _appModule.start(liveContext());
    final error = started.errorOrNull;
    if (error != null) return Result.err(error);
    return _appModule.service!.recognize(
      OcrRequest(
        imageBytes: Uint8List.fromList(
          img.encodePng(img.Image(width: 4, height: 3)),
        ),
        languages: const [],
        fast: false,
      ),
      context: context,
    );
  }

  @override
  Map<Object, String> get platformErrors => <Object, String>{
    AppFailure.unexpected(message: 'boom', code: 'native_boom'): 'native_boom',
    StateError('bad state'): zfaPlatformNativeErrorCode,
  };

  @override
  ZfaPlatformPort? registerWith() {
    registerOcrPlatform(platform);
    return ocrPlatform;
  }

  @override
  int get liveResourceCount => 0;
}

void main() {
  tearDown(resetOcrPlatformForTesting);

  final suite = ZfaPlatformConformanceSuite(
    harness: const ZfaConformanceHarness(
      group: group,
      test: test,
      expectEqual: expect,
      fail: fail,
      addTearDown: addTearDown,
    ),
    subject: _ConformanceSubject(),
  );

  suite.run();
}
