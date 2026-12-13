import 'package:zuraffa_core/zuraffa_core.dart';

import 'ocr_port.dart';
import 'ocr_service.dart';

/// A compiled OCR module, bound to [id] inside the owning adapter until
/// unloaded.
class OcrCompiledModule {
  final String id;
  final int byteLength;

  const OcrCompiledModule({required this.id, required this.byteLength});
}

/// The `zuraffa_ocr` composition unit: owns the [OcrService] over the
/// constructor-injected [port] and exposes it for the bootstrap lifecycle.
class OcrModule extends ZfaModule {
  /// The capability port this module composes its service over. When absent,
  /// the service starts over [UnwiredOcrPort] and surfaces typed
  /// `port_not_wired` failures.
  final OcrPort? port;

  OcrService? _service;

  OcrModule({this.port});

  @override
  String get id => 'zuraffa_ocr';

  @override
  Set<String> get dependsOn => const <String>{};

  @override
  void registerDescriptors(ZfaTypeRegistry registry) {}

  @override
  void configure(ZfaBootstrapBuilder builder) {}

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    _service ??= OcrService(port: port ?? const UnwiredOcrPort());
    return const Ok<void, AppFailure>(null);
  }

  /// The service this module started, or `null` before [start] / after
  /// [stop].
  OcrService? get service => _service;

  @override
  Future<void> stop() async {
    _service = null;
  }
}
