import 'dart:typed_data';

import 'package:zuraffa_core/zuraffa_core.dart';

import 'ocr_module.dart';
import 'ocr_port.dart';
import 'ocr_value.dart';

/// Facade over the [OcrPort]: owns the compiled-module registry
/// and turns lifecycle mistakes (double compile, call-before-compile)
/// into typed failures before they reach the platform.
class OcrService {
  final OcrPort port;
  final Map<String, OcrCompiledModule> _modules = {};

  OcrService({required this.port});

  /// The compiled modules currently held by this service.
  Set<String> get compiledModules => Set.unmodifiable(_modules.keys);

  Future<Result<bool, AppFailure>> supported(ZfaContext context) =>
      port.isSupported(context);

  Future<Result<OcrCompiledModule, AppFailure>> compile({
    required String id,
    required Uint8List bytes,
    required ZfaContext context,
  }) async {
    if (_modules.containsKey(id)) {
      return Result.err(
        AppFailure.conflict(
          message: 'Module "$id" is already compiled — unload it first.',
          code: 'already_compiled',
        ),
      );
    }
    final result = await port.compile(id: id, bytes: bytes, context: context);
    final module = result.valueOrNull;
    if (module != null) _modules[id] = module;
    return result;
  }

  Future<Result<List<OcrValue>, AppFailure>> call({
    required String id,
    required String export,
    List<OcrValue> args = const [],
    required ZfaContext context,
  }) {
    final failure = _requireCompiled(id);
    if (failure != null) return Future.value(Result.err(failure));
    return port.invoke(id: id, export: export, args: args, context: context);
  }

  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  }) async {
    final failure = _requireCompiled(id);
    if (failure != null) return Result.err(failure);
    final result = await port.unload(id: id, context: context);
    if (result.isOk) _modules.remove(id);
    return result;
  }

  AppFailure? _requireCompiled(String id) => _modules.containsKey(id)
      ? null
      : AppFailure.notFound(
          message: 'Module "$id" is not compiled — call compile() first.',
          code: 'not_compiled',
        );
}

/// A port placeholder used when no platform adapter was wired:
/// every operation surfaces the typed `port_not_wired` failure instead of
/// a null dereference at resolve time.
class UnwiredOcrPort implements OcrPort {
  const UnwiredOcrPort();

  static AppFailure get _failure => AppFailure.policyDenied(
    message:
        'No OcrPort was registered — wire the platform adapter '
        'for the running platform before resolving OcrService.',
    code: 'port_not_wired',
  );

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async =>
      Result.err(_failure);

  @override
  Future<Result<OcrCompiledModule, AppFailure>> compile({
    required String id,
    required Uint8List bytes,
    required ZfaContext context,
  }) async => Result.err(_failure);

  @override
  Future<Result<List<OcrValue>, AppFailure>> invoke({
    required String id,
    required String export,
    List<OcrValue> args = const [],
    required ZfaContext context,
  }) async => Result.err(_failure);

  @override
  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  }) async => Result.err(_failure);
}
