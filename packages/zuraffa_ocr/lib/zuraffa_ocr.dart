/// zuraffa_ocr — typed OCR support for the Zuraffa ecosystem.
///
/// A Zorphy v3 OCR domain (`OcrRequest` / `OcrResult` / `OcrTextBlock`), the
/// typed `OcrPort` and `OcrService.recognize` facade, and the `OcrModule`
/// composition unit. OS adapters implement the federated
/// `zuraffa_ocr_platform_interface` interface over an injected platform channel.
library;

export 'src/domain/ocr_request/ocr_request.dart';
export 'src/domain/ocr_result/ocr_result.dart';
export 'src/domain/ocr_text_block/ocr_text_block.dart';
export 'src/ocr_module.dart';
export 'src/ocr_port.dart';
export 'src/ocr_service.dart';
export 'src/platform_ocr_port.dart';
