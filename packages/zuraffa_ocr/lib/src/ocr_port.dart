import 'dart:typed_data';

import 'package:zuraffa_core/zuraffa_core.dart';

import 'ocr_module.dart';
import 'ocr_value.dart';

/// The platform-neutral port every adapter implements. Pure Dart — the
/// transport is injected behind the platform envelope, so tests run
/// offline with fake channels.
///
/// Every method takes a trailing [ZfaContext] and returns a typed
/// `Result`; a raw exception never crosses this boundary.
abstract class OcrPort {
  const OcrPort();

  /// Whether the host platform can run OCR at all.
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context);

  /// Compiles [bytes] and binds the result to [id].
  Future<Result<OcrCompiledModule, AppFailure>> compile({
    required String id,
    required Uint8List bytes,
    required ZfaContext context,
  });

  /// Invokes [export] on the compiled module [id].
  Future<Result<List<OcrValue>, AppFailure>> invoke({
    required String id,
    required String export,
    List<OcrValue> args = const [],
    required ZfaContext context,
  });

  /// Releases the compiled module [id].
  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  });
}
