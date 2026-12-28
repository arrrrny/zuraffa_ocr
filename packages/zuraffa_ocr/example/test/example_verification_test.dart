import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr/zuraffa_ocr.dart';
import 'package:zuraffa_ocr_android/zuraffa_ocr_android.dart';
import 'package:zuraffa_ocr_example/main.dart';
import 'package:zuraffa_ocr_ios/zuraffa_ocr_ios.dart';
import 'package:zuraffa_ocr_macos/zuraffa_ocr_macos.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

class _InMemoryOcrPort implements OcrPort {
  final List<String> calls = <String>[];
  OcrRequest? lastRequest;
  int disposeCount = 0;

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
    return Result.ok(
      OcrResult(
        text: 'hello memory',
        blocks: const [
          OcrTextBlock(
            text: 'hello memory',
            confidence: 0.99,
            left: 2,
            top: 4,
            width: 120,
            height: 20,
            language: 'en-US',
          ),
        ],
        language: 'en-US',
      ),
    );
  }

  @override
  Future<void> dispose() async {
    disposeCount++;
  }
}

class _FakeOcrPlatform extends OcrPlatform {
  _FakeOcrPlatform({this.available = true});

  final bool available;
  int disposeCount = 0;
  bool _disposed = false;
  ZfaContext? lastContext;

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
    lastContext = context;
    return const Result.ok(
      OcrPlatformText(
        text: 'platform line 1\nplatform line 2',
        language: 'en-US',
        blocks: [
          OcrPlatformTextBlock(
            text: 'platform line 1',
            confidence: 0.94,
            left: 10,
            top: 20,
            width: 200,
            height: 30,
            language: 'en-US',
          ),
          OcrPlatformTextBlock(
            text: 'platform line 2',
            confidence: 0.87,
            left: 10,
            top: 60,
            width: 190,
            height: 30,
          ),
        ],
      ),
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    disposeCount++;
  }
}

Uint8List _samplePng({int width = 4, int height = 3}) {
  final image = img.Image(width: width, height: height);
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  tearDown(resetOcrPlatformForTesting);

  test('REQ-01: Zorphy v3 OCR domain archetypes and companions', () {
    final png = _samplePng();

    // OcrRequest + wire/JSON round-trip + copyWith + fields + lenses + mock.
    final request = OcrRequest.fromTrusted(
      imageBytes: png,
      languages: const ['en-US', 'tr-TR'],
      fast: false,
    );
    final reqWire = OcrRequest.fromWire(request.toWire()).valueOrNull;
    final reqJsonDecoded =
        jsonDecode(jsonEncode(request.toJson())) as Map<String, dynamic>;
    final reqJson = OcrRequest.fromJson(reqJsonDecoded).valueOrNull;
    expect(reqWire, equals(request));
    expect(reqJson, equals(request));

    final fastRequest = request.copyWith(fast: true);
    expect(request.fast, isFalse);
    expect(fastRequest.fast, isTrue);
    expect(OcrRequestFields.all, hasLength(3));
    expect(OcrRequest.lenses.fast.get(request), isFalse);
    expect(
      OcrRequest.resolvePath(OcrRequest.fastPointer)?.get(fastRequest),
      isTrue,
    );
    expect(OcrRequestMockData.list(count: 2), hasLength(2));
    expect(OcrRequestMockData.single(seed: 1).fast, isA<bool>());

    // OcrTextBlock + integer confidence coercion probe + nullable clearing.
    const blockA = OcrTextBlock(
      text: 'Total',
      confidence: 0.92,
      left: 10,
      top: 20,
      width: 80,
      height: 16,
      language: 'en-US',
    );
    const blockB = OcrTextBlock(text: '42.00', confidence: 1.0);
    final blockWire = OcrTextBlock.fromWire(blockA.toWire()).valueOrNull;
    expect(blockWire, equals(blockA));

    // Probe: integer confidence in JSON must decode cleanly as double.
    final blockJsonMap =
        jsonDecode(jsonEncode(blockB.toJson())) as Map<String, dynamic>;
    blockJsonMap['confidence'] = 1;
    final blockIntConf = OcrTextBlock.fromJson(blockJsonMap).valueOrNull;
    expect(blockIntConf, isNotNull);
    expect(blockIntConf!.confidence, equals(1.0));
    expect(blockIntConf.confidence, isA<double>());

    final clearedBlock = blockA.copyWith(language: null);
    expect(blockA.language, 'en-US');
    expect(clearedBlock.language, isNull);
    expect(OcrTextBlockFields.all, hasLength(7));
    expect(OcrTextBlock.lenses.confidence.get(blockA), closeTo(0.92, 1e-9));
    expect(OcrTextBlockMockData.maybeSingle(seed: 3), isNotNull);

    // OcrResult + nested wire/JSON round-trip + copyWith + fields + lenses + mock.
    final result = OcrResult.fromTrusted(
      text: 'Total 42.00',
      blocks: const [blockA, blockB],
      language: 'en-US',
    );
    final resWire = OcrResult.fromWire(result.toWire()).valueOrNull;
    final resJsonDecoded =
        jsonDecode(jsonEncode(result.toJson())) as Map<String, dynamic>;
    final resJson = OcrResult.fromJson(resJsonDecoded).valueOrNull;
    expect(resWire, equals(result));
    expect(resJson, equals(result));

    final clearedResult = result.copyWith(language: null);
    expect(result.language, 'en-US');
    expect(clearedResult.language, isNull);
    expect(OcrResultFields.all, hasLength(3));
    expect(OcrResult.lenses.text.get(result), 'Total 42.00');
    expect(OcrResult.resolvePath(OcrResult.blocksPointer)?.get(result), [
      blockA,
      blockB,
    ]);
    expect(OcrResultMockData.list(count: 2), hasLength(2));

    // Verify zero-cost CopyWith/Fields/Lenses/MockData companions exist directly.
    expect(OcrRequestCopyWith, isA<Type>());
    expect(OcrResultCopyWith, isA<Type>());
    expect(OcrTextBlockCopyWith, isA<Type>());

    print(
      '[PASS] REQ-01: Zorphy v3 OCR domain archetypes & 12 companions verified '
      '(wire/JSON round-trip, copyWith null-clear, fields, lenses, mock data)',
    );
  });

  test('REQ-02: OcrService, ports, UnwiredOcrPort & OcrModule lifecycle', () async {
    final context = ZfaContext.root();
    final request = OcrRequest(
      imageBytes: _samplePng(),
      languages: const ['en-US'],
      fast: false,
    );

    // 1. UnwiredOcrPort returns typed port_not_wired failures.
    final unwiredService = OcrService(port: const UnwiredOcrPort());
    final unwiredSupported = await unwiredService.supported(context);
    final unwiredRecognize = await unwiredService.recognize(
      request,
      context: context,
    );
    expect(unwiredSupported.errorOrNull?.code, 'port_not_wired');
    expect(unwiredRecognize.errorOrNull?.code, 'port_not_wired');
    expect((await unwiredService.dispose(context)).isOk, isTrue);

    // 2. Custom in-memory OcrPort + cancelled ZfaContext short-circuit.
    final memoryPort = _InMemoryOcrPort();
    final memoryService = OcrService(port: memoryPort);
    expect((await memoryService.supported(context)).valueOrNull, isTrue);
    final memoryResult = await memoryService.recognize(
      request,
      context: context,
    );
    expect(memoryResult.valueOrNull?.text, 'hello memory');
    expect(memoryPort.calls, ['isSupported', 'recognize']);

    final cancellation = CancellationToken();
    cancellation.cancel('user aborted');
    final cancelledContext = ZfaContext.root(cancellation: cancellation);
    final callsBefore = memoryPort.calls.length;
    final aborted = await memoryService.recognize(
      request,
      context: cancelledContext,
    );
    expect(aborted.errorOrNull, isA<CancelledFailure>());
    expect(memoryPort.calls.length, callsBefore);
    expect((await memoryService.dispose(context)).isOk, isTrue);
    expect(memoryPort.disposeCount, 1);

    // WORKAROUND(federated-plugin-metadata): https://github.com/arrrrny/zuraffa_ocr/issues/30 — .workarounds/federated-plugin-metadata/workaround.md
    // Flutter prints missing default_package warnings because sibling adapters
    // omit flutter.plugin.platforms metadata; wire platforms explicitly via
    // registerOcrPlatform(...) / OcrModule(platform: ...) for offline runs.
    // 3. PlatformOcrPort unavailability check + OcrModule over fake platform.
    final unavailablePort = PlatformOcrPort(
      platform: _FakeOcrPlatform(available: false),
    );
    expect(
      (await unavailablePort.isSupported(context)).errorOrNull?.code,
      ocrPlatformMissingCode,
    );

    final fakePlatform = _FakeOcrPlatform();
    registerOcrPlatform(fakePlatform);
    final module = OcrModule();
    expect(module.service, isNull);
    expect((await module.start(context)).isOk, isTrue);
    expect(module.service, isNotNull);

    final moduleRes = await module.service!.recognize(
      request,
      context: context,
    );
    final ocr = moduleRes.valueOrNull!;
    expect(ocr.text, 'platform line 1\nplatform line 2');
    expect(ocr.language, 'en-US');
    expect(ocr.blocks, hasLength(2));
    expect(ocr.blocks.first.left, 10);
    expect(ocr.blocks.first.confidence, 0.94);
    expect(identical(fakePlatform.lastContext, context), isTrue);

    // Idempotent stop releases platform & resets registry slot.
    await module.stop();
    await module.stop();
    expect(module.service, isNull);
    expect(fakePlatform.disposeCount, 1);
    expect(ocrPlatform, isA<UnavailableOcrPlatform>());

    // Smoke-check all 3 federated sibling packages wired by path deps.
    Future<Object?> okChannel(String m, Map<String, Object?> a) async =>
        <String, Object?>{OcrWire.keyText: 'ok', OcrWire.keyBlocks: const []};
    expect(
      createAndroidOcrPlatform(channel: AndroidOcrChannel(invoke: okChannel)),
      isA<OcrPlatform>(),
    );
    expect(
      createIosOcrPlatform(channel: IosOcrChannel(invoke: okChannel)),
      isA<OcrPlatform>(),
    );
    expect(
      createMacosOcrPlatform(channel: MacosOcrChannel(invoke: okChannel)),
      isA<OcrPlatform>(),
    );

    print(
      '[PASS] REQ-02: OcrService, UnwiredOcrPort, PlatformOcrPort, '
      'OcrModule & federated sibling path wiring verified',
    );
  });

  testWidgets('Example app renders and runs offline OCR flow', (tester) async {
    await tester.pumpWidget(const ZuraffaOcrExampleApp());
    expect(find.text('zuraffa_ocr (v8) Offline Demo'), findsOneWidget);
    await tester.tap(find.text('Run Offline OCR Demo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('REQ-01 wire round-trip: OK'), findsOneWidget);
    expect(find.textContaining('port_not_wired'), findsOneWidget);
    expect(find.textContaining('Invoice #1042'), findsOneWidget);
    print('ALL CHECKS PASSED');
  });
}
