import 'dart:io';

import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

import 'android_ocr_channel.dart';

/// Android implementation of the federated [OcrPlatform].
///
/// It drives ML Kit Text Recognition v2 over the injected channel and
/// releases its native handles through [dispose]. The recognizer itself runs
/// in the native shell the channel reaches; the classifier, the parsing and
/// the coordinate normalization are the shared platform envelope's.
class AndroidOcrPlatform extends ChannelOcrPlatform {
  /// Creates the platform over [channel].
  AndroidOcrPlatform({required AndroidOcrChannel channel})
    : super(envelope: channel);

  bool _disposed = false;

  /// Whether this implementation has been torn down.
  bool get isDisposed => _disposed;

  @override
  bool get isAvailable => Platform.isAndroid;

  @override
  Future<void> register() async => registerOcrPlatform(this);

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    releaseOcrPlatform(this);
    _disposed = true;
  }
}
