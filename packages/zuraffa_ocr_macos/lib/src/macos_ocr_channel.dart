import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

/// The macOS channel: the shared [PlatformOcrEnvelope] machinery configured
/// with the Apple Vision taxonomy as a pure data set.
class MacosOcrChannel extends PlatformOcrEnvelope {
  /// Creates the channel over an injected transport.
  MacosOcrChannel({required super.invoke, super.timeout})
    : super(mapNativeError: mapVisionError);

  /// Maps the Vision taxonomy onto the typed failure vocabulary.
  ///
  /// `VNError` surfaces as a request failure with no text found or a bad
  /// image; permission and cancellation are the platform's, not Vision's.
  /// Everything unknown stays a non-retryable `UnexpectedFailure` preserving
  /// the native code.
  static AppFailure? mapVisionError(String code, String message) =>
      switch (code) {
        'user_cancelled' => AppFailure.cancelled(message: message, code: code),
        'timeout' => AppFailure.timeout(message: message, code: code),
        'permission_denied' => AppFailure.policyDenied(
          message: message,
          code: code,
        ),
        'unauthenticated' => AppFailure.unauthenticated(
          message: message,
          code: code,
        ),
        'api_unavailable' => AppFailure.network(message: message, code: code),
        'vision_no_text' => AppFailure.notFound(message: message, code: code),
        _ => AppFailure.unexpected(message: message, code: code),
      };
}
