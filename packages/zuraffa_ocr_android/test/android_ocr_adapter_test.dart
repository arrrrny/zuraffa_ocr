// Adapter test harness over a fake injected channel (success, taxonomy,
// timeout, unwired) for the v8 Result API.
import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr/zuraffa_ocr.dart';
import 'package:zuraffa_ocr_android/zuraffa_ocr_android.dart';

void main() {
  late ZfaContext context;

  setUp(() {
    context = ZfaContext.root();
  });

  group('AndroidOcrAdapter', () {
    test('isSupported decodes the native payload', () async {
      final channel = AndroidOcrChannel(
        invoke: (_, __) async => {'supported': true},
      );
      final port = AndroidOcrPort(channel: channel);

      expect((await port.isSupported(context)).valueOrNull, isTrue);
    });

    test('isSupported reports a malformed payload as typed failure', () async {
      final channel = AndroidOcrChannel(
        invoke: (_, __) async => {'supported': 'yes'},
      );
      final port = AndroidOcrPort(channel: channel);

      final result = await port.isSupported(context);

      expect(result.errorOrNull?.code, 'malformed_response');
    });

    test('invoke success decodes values through the envelope', () async {
      final channel = AndroidOcrChannel(
        invoke: (method, args) async => {
          'values': [42],
        },
      );
      final port = AndroidOcrPort(channel: channel);

      final values = await port.invoke(
        id: 'demo',
        export: 'run',
        args: const [OcrI32(1)],
        context: context,
      );

      expect(values.valueOrNull?.single, isA<OcrI32>());
    });

    test('native error payloads surface as typed failures', () async {
      final channel = AndroidOcrChannel(
        invoke: (_, __) async => {
          'error': {'code': 'not_supported', 'message': 'no wasm engine'},
        },
      );

      final result = await channel.call('isSupported', const {});

      expect(
        result.errorOrNull,
        isA<UnexpectedFailure>().having((f) => f.code, 'code', 'not_supported'),
      );
    });

    test('api_unavailable stays retryable', () async {
      final channel = AndroidOcrChannel(
        invoke: (_, __) async => {
          'error': {'code': 'api_unavailable', 'message': 'ocr service down'},
        },
      );

      final result = await channel.call('isSupported', const {});

      expect(result.errorOrNull?.code, 'api_unavailable');
      expect(result.errorOrNull?.isRetryable, isTrue);
    });

    test('timeout surfaces as the typed timeout failure', () async {
      final channel = AndroidOcrChannel(
        invoke: (_, __) => Completer<Map<String, Object?>>().future,
        timeout: const Duration(milliseconds: 20),
      );

      final result = await channel.call('isSupported', const {});

      expect(result.errorOrNull, isA<TimeoutFailure>());
    });

    test('without a wired channel registration stays safe and typed', () async {
      final port = createAndroidOcrPort();

      final result = await port.isSupported(context);

      expect(result.errorOrNull?.code, 'channel_not_wired');
    });
  });
}
