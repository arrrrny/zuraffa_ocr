import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_platform/zuraffa_ocr_platform.dart';

/// The Android channel: the shared
/// [PlatformOcrEnvelope] machinery with the Android
/// taxonomy as a pure data set.
class AndroidOcrChannel {
  final ChannelInvoke invoke;
  final Duration timeout;

  const AndroidOcrChannel({
    required this.invoke,
    this.timeout = const Duration(seconds: 30),
  });

  Future<Result<Map<String, Object?>?, AppFailure>> call(
    String method,
    Map<String, Object?> args,
  ) => PlatformOcrEnvelope(
    invoke: invoke,
    timeout: timeout,
    mapNativeError: _mapNativeError,
  ).call(method, args);

  /// Maps the native Android taxonomy onto the typed failure vocabulary:
  /// a cancelled call, a timeout, a denied permission, an unauthenticated
  /// session and an unavailable OCR service each get their own variant;
  /// everything else (including unknown codes) is a non-retryable
  /// `UnexpectedFailure` preserving the code.
  static AppFailure _mapNativeError(String code, String message) =>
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
        _ => AppFailure.unexpected(message: message, code: code),
      };
}
