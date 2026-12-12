import 'dart:typed_data';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ocr/zuraffa_ocr.dart';

import 'android_ocr_channel.dart';

/// Android [OcrPort] over the typed [AndroidOcrChannel].
class AndroidOcrPort implements OcrPort {
  final AndroidOcrChannel channel;

  const AndroidOcrPort({required this.channel});

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async {
    final result = await channel.call('isSupported', const {});
    return result.flatMap((payload) {
      final supported = payload?['supported'];
      if (supported is! bool) {
        return Result.err(
          AppFailure.unexpected(
            message: 'The isSupported result carried no boolean flag.',
            code: 'malformed_response',
          ),
        );
      }
      return Result.ok(supported);
    });
  }

  @override
  Future<Result<OcrCompiledModule, AppFailure>> compile({
    required String id,
    required Uint8List bytes,
    required ZfaContext context,
  }) async {
    final result = await channel.call('compile', {'id': id, 'bytes': bytes});
    return result.map(
      (payload) => OcrCompiledModule(
        id: id,
        byteLength:
            (payload?['byteLength'] as num?)?.toInt() ?? bytes.lengthInBytes,
      ),
    );
  }

  @override
  Future<Result<List<OcrValue>, AppFailure>> invoke({
    required String id,
    required String export,
    List<OcrValue> args = const [],
    required ZfaContext context,
  }) async {
    final result = await channel.call('invoke', {
      'id': id,
      'export': export,
      'args': [for (final arg in args) arg.encode()],
    });
    return result.flatMap((payload) {
      final values = payload?['values'];
      if (values is! List) {
        return Result.err(
          AppFailure.unexpected(
            message: 'The invoke result carried no value list.',
            code: 'malformed_response',
          ),
        );
      }
      try {
        return Result.ok([for (final raw in values) OcrValue.decode(raw)]);
      } on AppFailure catch (failure) {
        return Result.err(failure);
      }
    });
  }

  @override
  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  }) async {
    final result = await channel.call('unload', {'id': id});
    return result.isErr
        ? Result.err(result.errorOrNull!)
        : Result<void, AppFailure>.ok(null);
  }
}
