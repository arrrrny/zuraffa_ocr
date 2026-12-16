import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:zuraffa_core/zuraffa_core.dart';

import 'domain/ocr_request/ocr_request.dart';

/// The pure, synchronous image work a recognition offloads to the
/// [ZfaComputePool].
///
/// Decoding and downscaling a large photo is the expensive part of an OCR
/// call that does not need the platform: running it on the caller's isolate
/// would starve the frame budget, so [OcrService] hands this function to the
/// pool and only the normalized bytes cross to the native engine.
abstract final class OcrImagePrep {
  /// The longest edge the native engines are asked to process. Beyond it the
  /// engines downscale internally with a worse filter, so doing it here is
  /// both cheaper and more predictable.
  static const int maxDimension = 4096;

  /// Decodes, orients and bounds [request]'s image.
  ///
  /// Throws a typed `invalid_image` [AppFailure] for empty or undecodable
  /// bytes: [ZfaComputePool] normalizes it through `AppFailure.from`, so the
  /// caller still receives a typed failure.
  static OcrRequest prepare(OcrRequest request) {
    if (request.imageBytes.isEmpty) {
      throw AppFailure.unexpected(
        message: 'The OCR request carried no image bytes.',
        code: 'invalid_image',
      );
    }
    final decoded = img.decodeImage(Uint8List.fromList(request.imageBytes));
    if (decoded == null) {
      throw AppFailure.unexpected(
        message: 'The OCR request bytes are not a decodable image.',
        code: 'invalid_image',
      );
    }
    final ifd = decoded.exif.imageIfd;
    final upright = !ifd.hasOrientation || ifd.orientation == 1;
    final longest = math.max(decoded.width, decoded.height);
    // Nothing to bake and nothing to downscale: hand the original request
    // over instead of re-encoding it (a PNG of a JPEG photo is several times
    // the payload, and the native engine decodes it anyway).
    if (upright && longest <= maxDimension) return request;
    var normalized = img.bakeOrientation(decoded);
    if (longest > maxDimension) {
      final scale = maxDimension / longest;
      normalized = img.copyResize(
        normalized,
        width: math.max(1, (normalized.width * scale).round()),
        height: math.max(1, (normalized.height * scale).round()),
        interpolation: img.Interpolation.average,
      );
    }
    return request.copyWith(imageBytes: img.encodePng(normalized));
  }
}
