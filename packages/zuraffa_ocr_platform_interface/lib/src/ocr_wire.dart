import 'dart:typed_data';

import 'package:zuraffa_core/zuraffa_core.dart';

import 'ocr_platform.dart';

/// The channel method names and payload keys the federated adapters share.
///
/// The native shell on the other side of the channel reads exactly these
/// names, so they live in the platform interface instead of being re-derived
/// (and drifting) in every OS package.
abstract final class OcrWire {
  /// The method answering whether the native OCR engine is available.
  static const String methodIsSupported = 'isSupported';

  /// The method running text recognition over an image.
  static const String methodRecognize = 'recognize';

  /// The image bytes (a `Uint8List` over a real channel).
  static const String keyImageBytes = 'imageBytes';

  /// The preferred recognition languages, BCP-47.
  static const String keyLanguages = 'languages';

  /// Whether the engine should prefer speed over accuracy.
  static const String keyFast = 'fast';

  /// The full recognized text.
  static const String keyText = 'text';

  /// The recognized blocks.
  static const String keyBlocks = 'blocks';

  /// The dominant detected language.
  static const String keyLanguage = 'language';

  /// A block's confidence.
  static const String keyConfidence = 'confidence';

  /// A block's pixel rectangle.
  static const String keyRect = 'rect';

  /// The rectangle's left edge.
  static const String keyLeft = 'left';

  /// The rectangle's top edge.
  static const String keyTop = 'top';

  /// The rectangle's width.
  static const String keyWidth = 'width';

  /// The rectangle's height.
  static const String keyHeight = 'height';

  /// The arguments of a [methodRecognize] call.
  static Map<String, Object?> requestArgs({
    required Uint8List imageBytes,
    required List<String> languages,
    required bool fast,
  }) => {
    keyImageBytes: imageBytes,
    keyLanguages: List<String>.unmodifiable(languages),
    keyFast: fast,
  };

  /// Decodes a native recognition payload into the typed platform result.
  ///
  /// A payload without a `text` string, or a block without one, is a
  /// `malformed_response` failure: the native side answered in a shape the
  /// contract does not define, and guessing would hide that.
  static Result<OcrPlatformText, AppFailure> decodeText(
    Map<String, Object?>? payload,
  ) {
    final text = payload?[keyText];
    if (text is! String) {
      return Result.err(
        AppFailure.unexpected(
          message: 'The recognition result carried no text string.',
          code: 'malformed_response',
        ),
      );
    }
    final rawBlocks = payload?[keyBlocks];
    final blocks = <OcrPlatformTextBlock>[];
    if (rawBlocks != null) {
      if (rawBlocks is! List) {
        return Result.err(
          AppFailure.unexpected(
            message: 'The recognition result blocks were not a list.',
            code: 'malformed_response',
          ),
        );
      }
      for (final raw in rawBlocks) {
        if (raw is! Map) {
          return Result.err(
            AppFailure.unexpected(
              message: 'A recognition block was not a map: $raw',
              code: 'malformed_response',
            ),
          );
        }
        final blockMap = _stringKeyed(raw);
        if (blockMap == null) return Result.err(_malformedBlock(raw));
        final block = _decodeBlock(blockMap);
        if (block == null) return Result.err(_malformedBlock(raw));
        blocks.add(block);
      }
    }
    final language = payload?[keyLanguage];
    return Result.ok(
      OcrPlatformText(
        text: text,
        blocks: List<OcrPlatformTextBlock>.unmodifiable(blocks),
        language: language is String ? language : null,
      ),
    );
  }

  static OcrPlatformTextBlock? _decodeBlock(Map<String, Object?> raw) {
    final text = raw[keyText];
    if (text is! String) return null;
    final rect = raw[keyRect];
    final rectMap = rect is Map
        ? _stringKeyed(rect) ?? const <String, Object?>{}
        : const <String, Object?>{};
    final confidence = raw[keyConfidence];
    final language = raw[keyLanguage];
    return OcrPlatformTextBlock(
      text: text,
      confidence: confidence is num
          ? confidence.toDouble().clamp(0.0, 1.0)
          : 1.0,
      left: _int(rectMap[keyLeft]),
      top: _int(rectMap[keyTop]),
      width: _int(rectMap[keyWidth]),
      height: _int(rectMap[keyHeight]),
      language: language is String ? language : null,
    );
  }

  static int _int(Object? value) => value is num ? value.toInt() : 0;

  /// [raw] with its keys narrowed to strings, or `null` when a key is not one.
  ///
  /// A malformed native map must surface as the typed `malformed_response`
  /// failure, never as the raw `TypeError` a direct cast throws.
  static Map<String, Object?>? _stringKeyed(Map raw) {
    for (final key in raw.keys) {
      if (key is! String) return null;
    }
    return Map<String, Object?>.from(raw);
  }

  static AppFailure _malformedBlock(Object? raw) => AppFailure.unexpected(
    message: 'A recognition block carried no text string: $raw',
    code: 'malformed_response',
  );
}
