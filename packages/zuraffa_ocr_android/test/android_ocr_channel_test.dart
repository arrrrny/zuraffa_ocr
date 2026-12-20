// Android channel envelope and taxonomy tests over a fake transport.
import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_android/zuraffa_ocr_android.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

void main() {
  late ZfaContext context;

  setUp(() {
    context = ZfaContext.root();
  });

  AndroidOcrChannel channel(
    FutureOr<Object?> Function(String method, Map<String, Object?> args)
    invoke, {
    Duration? timeout,
  }) => timeout == null
      ? AndroidOcrChannel(invoke: invoke)
      : AndroidOcrChannel(invoke: invoke, timeout: timeout);

  group('AndroidOcrChannel', () {
    test('a success payload decodes to the raw map', () async {
      final ocr = channel((method, args) async {
        expect(method, OcrWire.methodRecognize);
        return {'text': 'x'};
      });

      final result = await ocr.call(
        OcrWire.methodRecognize,
        const {},
        context: context,
      );

      expect(result.valueOrNull?['text'], 'x');
    });

    test('a known native code maps to its typed failure', () async {
      final ocr = channel(
        (_, _) async => {
          'error': {'code': 'mlkit_no_text', 'message': 'none'},
        },
      );

      final result = await ocr.call(
        OcrWire.methodRecognize,
        const {},
        context: context,
      );

      expect(result.errorOrNull, isA<NotFoundFailure>());
    });

    test('an unknown code stays unexpected carrying the native code', () async {
      final ocr = channel(
        (_, _) async => {
          'error': {'code': 'weird', 'message': 'boom'},
        },
      );

      final result = await ocr.call(
        OcrWire.methodRecognize,
        const {},
        context: context,
      );

      expect(
        result.errorOrNull,
        isA<UnexpectedFailure>().having((f) => f.code, 'code', 'weird'),
      );
    });

    test('a non-map payload is a typed malformed_response', () async {
      final ocr = channel((_, _) async => 'nope');

      final result = await ocr.call(
        OcrWire.methodRecognize,
        const {},
        context: context,
      );

      expect(result.errorOrNull?.code, 'malformed_response');
    });

    test('a transport throw crosses typed', () async {
      final ocr = channel((_, _) async => throw StateError('down'));

      final result = await ocr.call(
        OcrWire.methodRecognize,
        const {},
        context: context,
      );

      expect(result.errorOrNull, isA<UnexpectedFailure>());
    });

    test('the channel timeout is a typed timeout failure', () async {
      final ocr = channel(
        (_, _) => Completer<Object?>().future,
        timeout: const Duration(milliseconds: 20),
      );

      final result = await ocr.call(
        OcrWire.methodRecognize,
        const {},
        context: context,
      );

      expect(result.errorOrNull, isA<TimeoutFailure>());
    });
  });
}
