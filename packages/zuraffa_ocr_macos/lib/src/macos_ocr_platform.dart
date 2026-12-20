import 'dart:io';

import 'package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart';

import 'macos_ocr_channel.dart';

/// macOS implementation of the federated [OcrPlatform].
///
/// It drives Apple Vision text recognition over the injected channel and
/// releases its native handles through [dispose]. The Vision request itself
/// runs in the native shell the channel reaches; the classifier, the parsing
/// and the coordinate normalization are the shared platform envelope's.
class MacosOcrPlatform extends ChannelOcrPlatform {
  /// Creates the platform over [channel].
  MacosOcrPlatform({required MacosOcrChannel channel})
    : super(envelope: channel);

  bool _disposed = false;

  /// Whether this implementation has been torn down.
  bool get isDisposed => _disposed;

  @override
  bool get isAvailable => Platform.isMacOS;

  @override
  Future<void> register() async => registerOcrPlatform(this);

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    releaseOcrPlatform(this);
    _disposed = true;
  }
}
