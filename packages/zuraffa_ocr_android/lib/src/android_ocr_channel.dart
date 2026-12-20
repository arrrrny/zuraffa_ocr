import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

/// The Android channel: the shared [PlatformOcrEnvelope] machinery configured
/// with the ML Kit Text Recognition v2 taxonomy as a pure data set.
class AndroidOcrChannel extends PlatformOcrEnvelope {
  /// Creates the channel over an injected transport.
  AndroidOcrChannel({required super.invoke, super.timeout})
    : super(mapNativeError: mapMlKitError);

  /// Maps the ML Kit taxonomy onto the typed failure vocabulary.
  ///
  /// A missing model or an unavailable engine is retryable (the app can
  /// download the model); a bad image or a failed recognizer is not. Unknown
  /// codes stay a non-retryable `UnexpectedFailure` preserving the native
  /// code.
  static AppFailure? mapMlKitError(String code, String message) =>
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
        'mlkit_model_missing' => AppFailure.network(
          message: message,
          code: code,
        ),
        'mlkit_no_text' => AppFailure.notFound(message: message, code: code),
        _ => AppFailure.unexpected(message: message, code: code),
      };
}
