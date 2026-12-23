// OcrWire tests: the shared channel names, request payload and native decode.
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

void main() {
  group('OcrWire', () {
    test('encodes the request fields the native side reads', () {
      final args = OcrWire.requestArgs(
        imageBytes: Uint8List.fromList([1, 2, 3]),
        languages: const ['en-US', 'tr-TR'],
        fast: true,
      );

      expect(args[OcrWire.keyImageBytes], isA<Uint8List>());
      expect(args[OcrWire.keyLanguages], ['en-US', 'tr-TR']);
      expect(args[OcrWire.keyFast], isTrue);
    });

    test('decodes a full text payload into blocks', () {
      final decoded = OcrWire.decodeText({
        'text': 'hello world',
        'language': 'en-US',
        'blocks': [
          {
            'text': 'hello',
            'confidence': 0.98,
            'rect': {'left': 1, 'top': 2, 'width': 30, 'height': 10},
            'language': 'en-US',
          },
          {'text': 'world', 'confidence': 2.5},
        ],
      });

      final text = decoded.valueOrNull!;
      expect(text.text, 'hello world');
      expect(text.language, 'en-US');
      expect(text.blocks, hasLength(2));
      expect(text.blocks.first.left, 1);
      expect(text.blocks.first.width, 30);
      expect(text.blocks.last.confidence, 1.0, reason: 'confidence clamps');
    });

    test('a payload without text is a malformed_response failure', () {
      final decoded = OcrWire.decodeText({'blocks': <Object?>[]});

      expect(decoded.errorOrNull?.code, 'malformed_response');
    });

    test('a block without text is a malformed_response failure', () {
      final decoded = OcrWire.decodeText({
        'text': 'x',
        'blocks': [
          {'confidence': 0.5},
        ],
      });

      expect(decoded.errorOrNull?.code, 'malformed_response');
    });

    test(
      'a block map with non-string keys is a malformed_response failure',
      () {
        final decoded = OcrWire.decodeText({
          'text': 'x',
          'blocks': [
            {1: 'nope'},
          ],
        });

        expect(decoded.errorOrNull?.code, 'malformed_response');
      },
    );

    test('a rect map with non-string keys decodes as an absent rect', () {
      final decoded = OcrWire.decodeText({
        'text': 'x',
        'blocks': [
          {
            'text': 'x',
            'rect': {1: 2},
          },
        ],
      });

      expect(decoded.valueOrNull?.blocks.single.left, 0);
      expect(decoded.valueOrNull?.blocks.single.width, 0);
    });

    test('a block without confidence decodes as fully confident', () {
      final decoded = OcrWire.decodeText({
        'text': 'x',
        'blocks': [
          {'text': 'x'},
        ],
      });

      expect(decoded.valueOrNull?.blocks.single.confidence, 1.0);
    });
  });
}
