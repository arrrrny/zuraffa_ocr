// App-package test harness for the v8 Result API.
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr/zuraffa_ocr.dart';

class _RecordingPort implements OcrPort {
  final List<String> calls = [];

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async {
    calls.add('isSupported');
    return const Result<bool, AppFailure>.ok(true);
  }

  @override
  Future<Result<OcrCompiledModule, AppFailure>> compile({
    required String id,
    required Uint8List bytes,
    required ZfaContext context,
  }) async {
    calls.add('compile:$id');
    return Result.ok(
      OcrCompiledModule(id: id, byteLength: bytes.lengthInBytes),
    );
  }

  @override
  Future<Result<List<OcrValue>, AppFailure>> invoke({
    required String id,
    required String export,
    List<OcrValue> args = const [],
    required ZfaContext context,
  }) async {
    calls.add('invoke:$id:$export');
    return const Result<List<OcrValue>, AppFailure>.ok([OcrI32(42)]);
  }

  @override
  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  }) async {
    calls.add('unload:$id');
    return const Result<void, AppFailure>.ok(null);
  }
}

void main() {
  late ZfaContext context;

  setUp(() {
    context = ZfaContext.root();
  });

  group('OcrService', () {
    late _RecordingPort port;
    late OcrService service;

    setUp(() {
      port = _RecordingPort();
      service = OcrService(port: port);
    });

    test(
      'compile registers the module and call routes through the port',
      () async {
        final compiled = await service.compile(
          id: 'demo',
          bytes: Uint8List.fromList([1, 2, 3]),
          context: context,
        );

        expect(compiled.valueOrNull?.byteLength, 3);
        expect(service.compiledModules, contains('demo'));

        final results = await service.call(
          id: 'demo',
          export: 'run',
          args: const [OcrI32(1)],
          context: context,
        );

        expect(port.calls, contains('invoke:demo:run'));
        expect(results.valueOrNull?.single, isA<OcrI32>());
        expect((results.valueOrNull!.single as OcrI32).value, 42);
      },
    );

    test(
      'call before compile surfaces the typed not_compiled failure',
      () async {
        final result = await service.call(
          id: 'missing',
          export: 'run',
          context: context,
        );

        expect(result.isErr, isTrue);
        expect(result.errorOrNull?.code, 'not_compiled');
      },
    );

    test('double compile surfaces already_compiled', () async {
      await service.compile(id: 'demo', bytes: Uint8List(0), context: context);

      final result = await service.compile(
        id: 'demo',
        bytes: Uint8List(0),
        context: context,
      );

      expect(result.errorOrNull?.code, 'already_compiled');
    });

    test('unload releases the module and further calls fail typed', () async {
      await service.compile(id: 'demo', bytes: Uint8List(0), context: context);
      await service.unload(id: 'demo', context: context);

      expect(service.compiledModules, isNot(contains('demo')));
      final result = await service.call(
        id: 'demo',
        export: 'run',
        context: context,
      );
      expect(result.isErr, isTrue);
    });
  });

  group('OcrModule', () {
    test('without a port every call surfaces typed port_not_wired', () async {
      final module = OcrModule();
      final started = await module.start(context);

      expect(started.isOk, isTrue);
      final result = await module.service!.supported(context);
      expect(result.errorOrNull, isA<UnexpectedFailure>());
      expect(result.errorOrNull?.code, 'port_not_wired');
    });

    test('a second start without stop keeps the running service', () async {
      final module = OcrModule(port: _RecordingPort());
      await module.start(context);
      final first = module.service;

      await module.start(context);

      expect(identical(module.service, first), isTrue);
    });

    test('with a port the service is bound to it', () async {
      final module = OcrModule(port: _RecordingPort());
      await module.start(context);

      final result = await module.service!.supported(context);
      expect(result.valueOrNull, isTrue);
    });

    test('stop is idempotent and clears the service', () async {
      final module = OcrModule(port: _RecordingPort());
      await module.start(context);
      await module.stop();
      await module.stop();

      expect(module.service, isNull);
    });
  });

  group('OcrValue', () {
    test('round-trips through the channel encoding', () {
      final i32 = OcrValue.decode(OcrI32(7).encode());
      expect(i32, isA<OcrI32>());

      final i64 = OcrValue.decode(
        OcrI64(BigInt.parse('9007199254740993')).encode(),
      );
      expect((i64 as OcrI64).value, BigInt.parse('9007199254740993'));

      final f64 = OcrValue.decode(OcrF64(1.5).encode());
      expect((f64 as OcrF64).value, 1.5);
    });

    test('rejects payloads it cannot decode with a typed failure', () {
      expect(
        () => OcrValue.decode(const [1, 2, 3]),
        throwsA(
          isA<AppFailure>().having((f) => f.code, 'code', 'malformed_value'),
        ),
      );
    });
  });
}
