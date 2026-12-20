import 'dart:typed_data';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

import 'domain/ocr_request/ocr_request.dart';
import 'domain/ocr_result/ocr_result.dart';
import 'domain/ocr_text_block/ocr_text_block.dart';
import 'ocr_port.dart';

/// The [OcrPort] that speaks to a federated [OcrPlatform].
///
/// It maps the typed domain onto the platform wire contract and back, so the
/// domain never sees a raw channel map. [ownsPlatform] decides whether
/// [dispose] releases the platform: a port built by the composition owns what
/// it resolved, an injected one belongs to the caller.
class PlatformOcrPort implements OcrPort {
  /// Creates a port over [platform].
  const PlatformOcrPort({required this.platform, this.ownsPlatform = false});

  /// The platform implementation this port drives.
  final OcrPlatform platform;

  /// Whether [dispose] releases [platform].
  final bool ownsPlatform;

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async {
    if (!platform.isAvailable) {
      return Result.err(
        AppFailure.notFound(
          message:
              'No OCR implementation is available on this platform — '
              'register the OS adapter first.',
          code: ocrPlatformMissingCode,
        ),
      );
    }
    return const Result.ok(true);
  }

  @override
  Future<Result<OcrResult, AppFailure>> recognize(
    OcrRequest request,
    ZfaContext context,
  ) async {
    final result = await platform.recognize(
      imageBytes: Uint8List.fromList(request.imageBytes),
      languages: request.languages,
      fast: request.fast,
      context: context,
    );
    return result.map(_toDomain);
  }

  static OcrResult _toDomain(OcrPlatformText text) => OcrResult(
    text: text.text,
    blocks: [
      for (final block in text.blocks)
        OcrTextBlock(
          text: block.text,
          confidence: block.confidence,
          left: block.left,
          top: block.top,
          width: block.width,
          height: block.height,
          language: block.language,
        ),
    ],
    language: text.language,
  );

  @override
  Future<void> dispose() async {
    if (ownsPlatform) await platform.dispose();
  }
}
