import 'dart:async';

import 'package:zuraffa_core/zuraffa_core.dart';

/// The injected transport seam (moved from the adapters): the consuming
/// app (or native shell) supplies the actual channel call.
typedef ChannelInvoke = FutureOr<Object?> Function(
  String method,
  Map<String, Object?> args,
);

/// The adapter's taxonomy hook: map a native code to the typed failure, or
/// return null to fall through to the envelope default.
typedef PlatformErrorMapper = AppFailure? Function(String code, String message);

/// The shared channel envelope: every adapter platform call goes through
/// [call] and returns a typed `Result` — success payloads decode to the
/// returned map, native error payloads and thrown transport failures surface
/// as `AppFailure` variants, and a call past [timeout] surfaces as a
/// retryable `TimeoutFailure`. A raw exception never escapes.
class PlatformOcrEnvelope {
  final ChannelInvoke invoke;
  final Duration timeout;
  final PlatformErrorMapper? mapNativeError;

  const PlatformOcrEnvelope({
    required this.invoke,
    this.mapNativeError,
    this.timeout = const Duration(seconds: 30),
  });

  Future<Result<Map<String, Object?>?, AppFailure>> call(
    String method,
    Map<String, Object?> args,
  ) async {
    Object? raw;
    try {
      raw = await Future.sync(() => invoke(method, args)).timeout(timeout);
    } on TimeoutException {
      return Result.err(
        AppFailure.timeout(
          message: 'The platform call "$method" exceeded the timeout window.',
          code: 'timeout',
        ),
      );
    } on AppFailure catch (failure) {
      return Result.err(failure);
    } catch (error, stackTrace) {
      return Result.err(AppFailure.from(error, stackTrace));
    }
    if (raw == null) return const Result.ok(null);
    if (raw is! Map) {
      return Result.err(
        AppFailure.unexpected(
          message:
              'The platform call "$method" returned a non-map payload: $raw',
          code: 'malformed_response',
        ),
      );
    }
    final result = Map<String, Object?>.from(raw);
    final error = result['error'];
    if (error is Map) {
      return Result.err(_typedError(Map<String, Object?>.from(error)));
    }
    return Result.ok(result);
  }

  /// Evaluates the adapter's taxonomy hook, falling back to a typed
  /// `UnexpectedFailure` carrying the native code.
  AppFailure _typedError(Map<String, Object?> error) {
    final code = (error['code'] as String?) ?? 'unknown';
    final message = (error['message'] as String?) ?? '';
    return mapNativeError?.call(code, message) ??
        AppFailure.unexpected(message: message, code: code);
  }
}
