// Envelope, wire and registry contract tests for the v8 platform interface.
import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

void main() {
  late ZfaContext context;

  setUp(() {
    context = ZfaContext.root();
  });

  group('PlatformOcrEnvelope', () {
    test('decodes success payloads', () async {
      final envelope = PlatformOcrEnvelope(
        invoke: (_, _) async => {'supported': true},
      );

      final result = await envelope.call(
        'isSupported',
        const {},
        context: context,
      );

      expect(result.valueOrNull, {'supported': true});
    });

    test('native error payloads surface through the taxonomy', () async {
      final envelope = PlatformOcrEnvelope(
        invoke: (_, _) async => {
          'error': {'code': 'not_supported', 'message': 'no engine'},
        },
        mapNativeError: (code, message) =>
            AppFailure.timeout(message: message, code: code),
      );

      final result = await envelope.call(
        'isSupported',
        const {},
        context: context,
      );

      expect(
        result.errorOrNull,
        isA<TimeoutFailure>().having((f) => f.code, 'code', 'not_supported'),
      );
    });

    test(
      'unmapped native codes fall through to an unexpected failure',
      () async {
        final envelope = PlatformOcrEnvelope(
          invoke: (_, _) async => {
            'error': {'code': 'weird', 'message': 'unexpected'},
          },
        );

        final result = await envelope.call(
          'isSupported',
          const {},
          context: context,
        );

        expect(
          result.errorOrNull,
          isA<UnexpectedFailure>().having((f) => f.code, 'code', 'weird'),
        );
      },
    );

    test('a past-timeout call surfaces as the typed timeout failure', () async {
      final envelope = PlatformOcrEnvelope(
        invoke: (_, _) => Completer<Map<String, Object?>>().future,
        timeout: const Duration(milliseconds: 20),
      );

      final result = await envelope.call(
        'isSupported',
        const {},
        context: context,
      );

      expect(result.errorOrNull, isA<TimeoutFailure>());
    });

    test('non-map payloads surface as malformed_response', () async {
      final envelope = PlatformOcrEnvelope(invoke: (_, _) async => [1, 2, 3]);

      final result = await envelope.call('batch', const {}, context: context);

      expect(result.errorOrNull?.code, 'malformed_response');
      expect(
        result.errorOrNull?.message,
        contains('non-map payload'),
        reason: 'the diagnostic names the shape it rejected',
      );
    });

    test('the default channel timeout is 30 seconds', () {
      final envelope = PlatformOcrEnvelope(invoke: (_, _) async => null);

      expect(envelope.timeout, const Duration(seconds: 30));
    });

    test(
      'thrown transport failures are normalized to a typed failure',
      () async {
        final envelope = PlatformOcrEnvelope(
          invoke: (_, _) => throw StateError('boom'),
        );

        final result = await envelope.call(
          'isSupported',
          const {},
          context: context,
        );

        expect(result.errorOrNull, isA<UnexpectedFailure>());
      },
    );

    test('an already-typed failure passes through unchanged', () async {
      final envelope = PlatformOcrEnvelope(
        invoke: (_, _) => throw AppFailure.cancelled(message: 'stop'),
      );

      final result = await envelope.call(
        'isSupported',
        const {},
        context: context,
      );

      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('a cancelled context never reaches the platform', () async {
      final cancellation = CancellationToken();
      final cancelled = ZfaContext.root(cancellation: cancellation);
      cancellation.cancel('operator cancelled');
      var invoked = false;
      final envelope = PlatformOcrEnvelope(
        invoke: (_, _) async {
          invoked = true;
          return {'supported': true};
        },
      );

      final result = await envelope.call(
        'isSupported',
        const {},
        context: cancelled,
      );

      expect(invoked, isFalse);
      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('a value arriving after cancellation is discarded', () async {
      final cancellation = CancellationToken();
      final live = ZfaContext.root(cancellation: cancellation);
      final pending = Completer<Map<String, Object?>>();
      final envelope = PlatformOcrEnvelope(invoke: (_, _) => pending.future);

      final call = envelope.call('isSupported', const {}, context: live);
      cancellation.cancel('operator cancelled');
      pending.complete({'supported': true});

      final result = await call;
      expect(result.errorOrNull, isA<CancelledFailure>());
    });
  });
}
