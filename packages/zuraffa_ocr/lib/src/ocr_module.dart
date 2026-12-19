import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

import 'ocr_service.dart';
import 'platform_ocr_port.dart';

/// The `zuraffa_ocr` composition unit: owns the [OcrService] over the
/// resolved [OcrPlatform] and tears it down on [stop].
class OcrModule extends ZfaModule {
  /// Creates the module.
  ///
  /// [platform] pins the implementation (a test fake, or an adapter the
  /// composition already resolved); when absent the process-wide
  /// [ocrPlatform] registry is used and released on [stop].
  OcrModule({this.platform, this.computePool = const InlineComputePool()});

  /// The pinned platform implementation, or `null` to use the registry.
  final OcrPlatform? platform;

  /// The off-main-isolate seam passed to the service.
  final ZfaComputePool computePool;

  OcrService? _service;
  OcrPlatform? _registryPlatform;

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
    if (_service != null) return const Result.ok(null);
    final pinned = platform;
    final resolved = pinned ?? ocrPlatform;
    _registryPlatform = pinned == null ? resolved : null;
    _service = OcrService(
      port: PlatformOcrPort(platform: resolved, ownsPlatform: true),
      computePool: computePool,
    );
    return const Result.ok(null);
  }

  /// The service this module started, or `null` before [start] / after
  /// [stop].
  OcrService? get service => _service;

  @override
  Future<void> stop() async {
    final service = _service;
    if (service == null) return;
    _service = null;
    await service.dispose(ZfaContext.root());
    final registryPlatform = _registryPlatform;
    if (registryPlatform != null) {
      _registryPlatform = null;
      releaseOcrPlatform(registryPlatform);
    }
  }
}
