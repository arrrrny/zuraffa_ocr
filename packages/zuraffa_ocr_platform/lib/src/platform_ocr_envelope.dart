import 'dart:async';

import 'package:zuraffa_core/zuraffa_core.dart';

import 'ocr_platform.dart';

/// The shared channel envelope: every adapter platform call goes through
/// [call] and returns a typed `Result`.
///
/// The call is bounded by the caller's [ZfaContext] through
/// [ZfaPlatformCallGuard] (a done context never reaches the platform, and a
/// value arriving after cancellation is discarded), by the channel [timeout]
/// on top of it, and by the adapter's [mapNativeError] taxonomy. Success
/// payloads decode to the returned map; native error payloads and thrown
/// transport failures surface as `AppFailure` variants. A raw exception never
/// escapes.
class PlatformOcrEnvelope {
  /// Creates an envelope over [invoke].
  const PlatformOcrEnvelope({
    required this.invoke,
    this.mapNativeError,
    this.timeout = const Duration(seconds: 30),
  });

  /// The injected transport.
  final OcrChannelInvoke invoke;

  /// The adapter's native-code taxonomy.
  final OcrNativeErrorMapper? mapNativeError;

  /// The channel timeout, applied inside the context's own deadline.
  final Duration timeout;

  /// Invokes [method] with [args] under [context].
  Future<Result<Map<String, Object?>?, AppFailure>> call(
    String method,
    Map<String, Object?> args, {
    required ZfaContext context,
  }) async {
    final result = await const ZfaPlatformCallGuard().run<Object?>(
      () => Future.sync(() => invoke(method, args)).timeout(timeout),
      context: context,
    );
    return result.flatMap(_decodePayload);
  }

  Result<Map<String, Object?>?, AppFailure> _decodePayload(Object? raw) {
    if (raw == null) return const Result.ok(null);
    if (raw is! Map) {
      return Result.err(
        AppFailure.unexpected(
          message: 'The platform call returned a non-map payload: $raw',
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
