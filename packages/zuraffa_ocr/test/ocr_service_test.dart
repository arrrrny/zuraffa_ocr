// Domain, service and module contract tests for the v8 OCR API.
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr/zuraffa_ocr.dart';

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

class _ThrowingDisposePort extends _RecordingPort {
  @override
  Future<void> dispose() async {
    throw StateError('teardown failed');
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

      final result = await service.dispose(context);

      expect(result.isOk, isTrue);
      expect(port.disposed, 1);
    });

    test('dispose tears the port down on a done context', () async {
      final cancellation = CancellationToken();
      final cancelled = ZfaContext.root(cancellation: cancellation);
      cancellation.cancel('stop');
      final port = _RecordingPort();
      final service = OcrService(port: port);

      final result = await service.dispose(cancelled);

      expect(port.disposed, 1, reason: 'teardown must not be skipped');
      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('a throwing dispose is normalized to a typed failure', () async {
      final service = OcrService(port: _ThrowingDisposePort());

      final result = await service.dispose(context);

      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.message, contains('teardown failed'));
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
