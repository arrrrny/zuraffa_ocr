/// zuraffa_ocr_platform_interface — the endorsed federated platform interface for OCR.
///
/// It owns the [OcrPlatform] contract (a [ZfaPlatformPort] with a lifecycle),
/// the process-wide resettable registry the OS implementations register
/// into, the shared channel envelope honoring `ZfaContext`, and the wire
/// names both sides of the channel speak.
library;

export 'src/channel_ocr_platform.dart';
export 'src/ocr_platform.dart';
export 'src/ocr_wire.dart';
export 'src/platform_ocr_envelope.dart';
