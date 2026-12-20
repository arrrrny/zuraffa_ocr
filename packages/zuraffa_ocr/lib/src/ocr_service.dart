import 'package:zuraffa_core/zuraffa_core.dart';

import 'domain/ocr_request/ocr_request.dart';
import 'domain/ocr_result/ocr_result.dart';
import 'ocr_image_prep.dart';
import 'ocr_port.dart';

/// Facade over the [OcrPort]: the typed entry point of the OCR domain.
///
/// It owns the cooperative-context discipline around a recognition (never
/// start on a done context, never return a value that arrived after a cancel)
/// and offloads the heavy image preparation to the [ZfaComputePool] before the
/// platform is asked to recognize anything.
class OcrService {
  /// Creates the service over [port], offloading through [computePool].
  OcrService({
    required this.port,
    this.computePool = const InlineComputePool(),
  });

  /// The platform-facing port.
  final OcrPort port;

  /// The off-main-isolate seam for pure image work.
  final ZfaComputePool computePool;

  /// Whether the host can run OCR, honoring [context].
  Future<Result<bool, AppFailure>> supported(ZfaContext context) async {
    final abort = context.abortFailure;
    if (abort != null) return Result.err(abort);
    return port.isSupported(context);
  }

  /// Recognizes the text in [request] under [context].
  ///
  /// The image is prepared on [computePool]; a done context short-circuits
  /// both that step and the platform call, and a result arriving after a
  /// cancel is discarded in favour of the abort failure.
  Future<Result<OcrResult, AppFailure>> recognize(
    OcrRequest request, {
    required ZfaContext context,
  }) async {
    final prepared = await computePool.run<OcrRequest, OcrRequest>(
      request,
      OcrImagePrep.prepare,
      context: context,
    );
    final normalized = prepared.valueOrNull;
    if (normalized == null) return Result.err(prepared.errorOrNull!);

    final result = await port.recognize(normalized, context);
    final abort = context.abortFailure;
    if (abort != null) return Result.err(abort);
    return result;
  }

  /// Releases the port's resources under [context].
  ///
  /// Teardown always runs: a done context must not leak whatever the port
  /// holds, so the abort failure is reported only after [OcrPort.dispose]
  /// completes. The outcome is a typed `Result` instead of a raw exception.
  Future<Result<void, AppFailure>> dispose(ZfaContext context) async {
    try {
      await port.dispose();
    } on Object catch (error, stackTrace) {
      return Result.err(AppFailure.from(error, stackTrace));
    }
    final abort = context.abortFailure;
    if (abort != null) return Result.err(abort);
    return const Result.ok(null);
  }
}
