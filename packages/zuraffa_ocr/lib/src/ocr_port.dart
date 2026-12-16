import 'package:zuraffa_core/zuraffa_core.dart';

import 'domain/ocr_request/ocr_request.dart';
import 'domain/ocr_result/ocr_result.dart';

/// The typed OCR port the application depends on.
///
/// It is the domain-facing half of the federated seam: implementations bridge
/// to an `OcrPlatform` (or a fake), and every method takes a trailing
/// [ZfaContext] and returns a typed `Result`. A raw exception never crosses
/// this boundary.
abstract class OcrPort {
  const OcrPort();

  /// Whether the host can run OCR at all.
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context);

  /// Recognizes the text in [request].
  Future<Result<OcrResult, AppFailure>> recognize(
    OcrRequest request,
    ZfaContext context,
  );

  /// Releases every resource held behind this port.
  Future<void> dispose();
}

/// A port placeholder used when no platform adapter was wired: every
/// operation surfaces the typed `port_not_wired` failure instead of a null
/// dereference at resolve time.
class UnwiredOcrPort implements OcrPort {
  const UnwiredOcrPort();

  static AppFailure get _failure => AppFailure.unexpected(
    message:
        'No OcrPort was registered — wire the platform adapter '
        'for the running platform before resolving OcrService.',
    code: 'port_not_wired',
  );

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async =>
      Result.err(_failure);

  @override
  Future<Result<OcrResult, AppFailure>> recognize(
    OcrRequest request,
    ZfaContext context,
  ) async => Result.err(_failure);

  @override
  Future<void> dispose() async {}
}
