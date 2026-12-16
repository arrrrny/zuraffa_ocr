// Domain, service and module contract tests for the v8 OCR API.
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr/zuraffa_ocr.dart';
import 'package:zuraffa_ocr_platform/zuraffa_ocr_platform.dart';

class _RecordingPort implements OcrPort {
  final List<String> calls = [];
  OcrRequest? lastRequest;
  ZfaContext? lastContext;
  int disposed = 0;

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async {
    calls.add('isSupported');
    return const Result.ok(true);
  }

  @override
  Future<Result<OcrResult, AppFailure>> recognize(
    OcrRequest request,
    ZfaContext context,
  ) async {
    calls.add('recognize');
    lastRequest = request;
    lastContext = context;
    return Result.ok(
      OcrResult(
        text: 'hello',
        blocks: const [
          OcrTextBlock(
            text: 'hello',
            confidence: 0.9,
            left: 1,
            top: 2,
            width: 3,
            height: 4,
          ),
        ],
      ),
    );
  }

  @override
  Future<void> dispose() async {
    disposed++;
  }
}

class _RecordingComputePool implements ZfaComputePool {
  int runs = 0;
  ZfaContext? lastContext;

  @override
  Future<Result<O, AppFailure>> run<I, O>(
    I input,
    O Function(I) work, {
    ZfaContext? context,
  }) async {
    runs++;
    lastContext = context;
    try {
      return Result.ok(work(input));
    } on Object catch (error, stackTrace) {
      return Result.err(AppFailure.from(error, stackTrace));
    }
  }
}

class _RecordingPlatform implements OcrPlatform {
  int disposed = 0;
  bool _released = false;
  OcrPlatformText? answer;
  AppFailure? failure;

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
    final failure = this.failure;
    if (failure != null) return Result.err(failure);
    return Result.ok(
      answer ??
          const OcrPlatformText(
            text: 'native text',
            blocks: [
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
  }

  @override
  Future<void> dispose() async {
    if (_released) return;
    _released = true;
    disposed++;
  }
}

Uint8List _pngBytes({int width = 4, int height = 3}) {
  final image = img.Image(width: width, height: height);
  return Uint8List.fromList(img.encodePng(image));
}

OcrRequest _request({List<int>? imageBytes}) => OcrRequest(
  imageBytes: imageBytes ?? _pngBytes(),
  languages: const ['en-US'],
  fast: false,
);

void main() {
  late ZfaContext context;

  setUp(() {
    context = ZfaContext.root();
  });

  group('OcrService.recognize', () {
    test('maps the native answer into the typed domain', () async {
      final port = _RecordingPort();
      final service = OcrService(port: port);

      final result = await service.recognize(_request(), context: context);

      final ocr = result.valueOrNull!;
      expect(ocr.text, 'hello');
      expect(ocr.blocks.single.text, 'hello');
      expect(ocr.blocks.single.width, 3);
      expect(port.calls, ['recognize']);
    });

    test('offloads image preparation through the compute pool', () async {
      final pool = _RecordingComputePool();
      final port = _RecordingPort();
      final service = OcrService(port: port, computePool: pool);

      final result = await service.recognize(_request(), context: context);

      expect(result.isOk, isTrue);
      expect(pool.runs, 1);
      expect(identical(pool.lastContext, context), isTrue);
      expect(port.lastRequest!.imageBytes, isNotEmpty);
    });

    test('an upright image within bounds reaches the port untouched', () async {
      final port = _RecordingPort();
      final service = OcrService(port: port);
      final request = _request();

      await service.recognize(request, context: context);

      expect(
        port.lastRequest!.imageBytes,
        same(request.imageBytes),
        reason: 'no orientation bake and no downscale means no re-encode',
      );
    });

    test('an oversized image is downscaled before the port', () async {
      final image = img.Image(width: 4196, height: 100);
      final request = OcrRequest(
        imageBytes: Uint8List.fromList(img.encodePng(image)),
        languages: const [],
        fast: false,
      );
      final port = _RecordingPort();
      final service = OcrService(port: port);

      await service.recognize(request, context: context);

      final prepared = img.decodeImage(
        Uint8List.fromList(port.lastRequest!.imageBytes),
      )!;
      expect(prepared.width, 4096, reason: 'the longest edge is bounded');
      expect(prepared.height, lessThan(100));
    });

    test('a cancelled context never reaches the port', () async {
      final cancellation = CancellationToken();
      final cancelled = ZfaContext.root(cancellation: cancellation);
      cancellation.cancel('operator cancelled');
      final port = _RecordingPort();
      final service = OcrService(port: port);

      final result = await service.recognize(_request(), context: cancelled);

      expect(result.errorOrNull, isA<CancelledFailure>());
      expect(port.calls, isEmpty);
    });

    test('an invalid image fails typed before the port is called', () async {
      final port = _RecordingPort();
      final service = OcrService(port: port);

      final result = await service.recognize(
        _request(imageBytes: const [1, 2, 3]),
        context: context,
      );

      expect(result.errorOrNull?.code, 'invalid_image');
      expect(port.calls, isEmpty);
    });

    test('supported short-circuits on a done context', () async {
      final cancellation = CancellationToken();
      final cancelled = ZfaContext.root(cancellation: cancellation);
      cancellation.cancel('stop');
      final port = _RecordingPort();
      final service = OcrService(port: port);

      final result = await service.supported(cancelled);

      expect(result.errorOrNull, isA<CancelledFailure>());
      expect(port.calls, isEmpty);
    });

    test('dispose reaches the port', () async {
      final port = _RecordingPort();
      final service = OcrService(port: port);

      await service.dispose();

      expect(port.disposed, 1);
    });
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

    test('a platform failure crosses typed', () async {
      final platform = _RecordingPlatform()
        ..failure = AppFailure.timeout(message: 'slow');
      final port = PlatformOcrPort(platform: platform);

      final result = await port.recognize(_request(), context);

      expect(result.errorOrNull, isA<TimeoutFailure>());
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

  group('OcrModule', () {
    tearDown(resetOcrPlatformForTesting);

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

  group('Ocr domain wire codec', () {
    test('OcrRequest round-trips through the wire', () {
      final request = _request();

      final decoded = OcrRequest.fromWire(request.toWire());

      expect(decoded.valueOrNull?.imageBytes, request.imageBytes);
      expect(decoded.valueOrNull?.languages, ['en-US']);
      expect(decoded.valueOrNull?.fast, isFalse);
    });

    test('OcrResult round-trips nested blocks through the wire', () {
      final result = OcrResult(
        text: 'ab',
        blocks: const [
          OcrTextBlock(text: 'a', confidence: 0.5, language: 'en-US'),
          OcrTextBlock(text: 'b', confidence: 1.0),
        ],
      );

      final decoded = OcrResult.fromWire(result.toWire());

      expect(decoded.valueOrNull?.blocks, hasLength(2));
      expect(decoded.valueOrNull?.blocks.first.language, 'en-US');
    });
  });
}
