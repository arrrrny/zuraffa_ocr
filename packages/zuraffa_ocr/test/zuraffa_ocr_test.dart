// The barrel is the app-facing public surface: every documented entry point
// must be reachable through `package:zuraffa_ocr/zuraffa_ocr.dart`.
import 'package:test/test.dart';
import 'package:zuraffa_ocr/zuraffa_ocr.dart';

void main() {
  group('zuraffa_ocr barrel', () {
    test('exports the domain types', () {
      expect(OcrRequest.new, isA<Function>());
      expect(OcrResult.new, isA<Function>());
      expect(OcrTextBlock.new, isA<Function>());
    });

    test('exports the port, service and module entry points', () {
      expect(OcrPort, isA<Type>());
      expect(const UnwiredOcrPort(), isA<OcrPort>());
      expect(OcrService.new, isA<Function>());
      expect(OcrModule.new, isA<Function>());
      expect(PlatformOcrPort.new, isA<Function>());
    });
  });
}
