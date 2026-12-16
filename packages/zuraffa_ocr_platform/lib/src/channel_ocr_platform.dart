import 'dart:typed_data';

import 'package:zuraffa_core/zuraffa_core.dart';

import 'ocr_platform.dart';
import 'ocr_wire.dart';
import 'platform_ocr_envelope.dart';

/// The shared [OcrPlatform] half every channel-backed OS adapter reuses.
///
/// [recognize] speaks the wire contract through [envelope], which honors the
/// caller's [ZfaContext] at both ends of the call and applies the engine
/// taxonomy. An OS package supplies only its availability, its registration
/// and its teardown.
abstract class ChannelOcrPlatform implements OcrPlatform {
  /// Creates the platform over [envelope].
  const ChannelOcrPlatform({required this.envelope});

  /// The channel envelope carrying the transport and the engine taxonomy.
  final PlatformOcrEnvelope envelope;

  @override
  Future<Result<OcrPlatformText, AppFailure>> recognize({
    required Uint8List imageBytes,
    required List<String> languages,
    required bool fast,
    required ZfaContext context,
  }) async {
    final payload = await envelope.call(
      OcrWire.methodRecognize,
      OcrWire.requestArgs(
        imageBytes: imageBytes,
        languages: languages,
        fast: fast,
      ),
      context: context,
    );
    return payload.flatMap(OcrWire.decodeText);
  }
}
