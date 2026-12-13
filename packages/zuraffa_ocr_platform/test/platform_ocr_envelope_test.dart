// Envelope contract tests for the v8 Result API.
import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_platform/zuraffa_ocr_platform.dart';

void main() {
  group('PlatformOcrEnvelope', () {
    test('decodes success payloads', () async {
      final envelope = PlatformOcrEnvelope(
        invoke: (_, __) async => {'supported': true},
      );

      final result = await envelope.call('isSupported', const {});

      expect(result.valueOrNull, {'supported': true});
    });

    test('native error payloads surface through the taxonomy', () async {
      final envelope = PlatformOcrEnvelope(
        invoke: (_, __) async => {
          'error': {'code': 'not_supported', 'message': 'no engine'},
        },
        mapNativeError: (code, message) =>
            AppFailure.timeout(message: message, code: code),
      );

      final result = await envelope.call('isSupported', const {});

      expect(
        result.errorOrNull,
        isA<TimeoutFailure>().having((f) => f.code, 'code', 'not_supported'),
      );
    });

    test(
      'unmapped native codes fall through to an unexpected failure',
      () async {
        final envelope = PlatformOcrEnvelope(
          invoke: (_, __) async => {
            'error': {'code': 'weird', 'message': 'unexpected'},
          },
        );

        final result = await envelope.call('isSupported', const {});

        expect(
          result.errorOrNull,
          isA<UnexpectedFailure>().having((f) => f.code, 'code', 'weird'),
        );
      },
    );

    test('a past-timeout call surfaces as the typed timeout failure', () async {
      final envelope = PlatformOcrEnvelope(
        invoke: (_, __) => Completer<Map<String, Object?>>().future,
        timeout: const Duration(milliseconds: 20),
      );

      final result = await envelope.call('isSupported', const {});

      expect(result.errorOrNull, isA<TimeoutFailure>());
    });

    test('non-map payloads surface as malformed_response', () async {
      final envelope = PlatformOcrEnvelope(invoke: (_, __) async => [1, 2, 3]);

      final result = await envelope.call('batch', const {});

      expect(result.errorOrNull?.code, 'malformed_response');
    });

    test(
      'thrown transport failures are normalized to a typed failure',
      () async {
        final envelope = PlatformOcrEnvelope(
          invoke: (_, __) => throw StateError('boom'),
        );

        final result = await envelope.call('isSupported', const {});

        expect(result.errorOrNull, isA<UnexpectedFailure>());
      },
    );

    test('an already-typed failure passes through unchanged', () async {
      final envelope = PlatformOcrEnvelope(
        invoke: (_, __) => throw AppFailure.cancelled(message: 'stop'),
      );

      final result = await envelope.call('isSupported', const {});

      expect(result.errorOrNull, isA<CancelledFailure>());
    });
  });
}
