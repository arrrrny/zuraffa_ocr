import 'macos_ocr_channel.dart';
import 'macos_ocr_platform.dart';

/// Builds the macOS [MacosOcrPlatform] over an injected [channel].
///
/// Without a channel every call surfaces the typed `channel_not_wired`
/// failure instead of a null dereference.
MacosOcrPlatform createMacosOcrPlatform({
  MacosOcrChannel? channel,
  Duration? timeout,
}) {
  final MacosOcrChannel wired;
  if (channel == null) {
    wired = MacosOcrChannel(
      invoke: (_, _) async => {
        'error': {
          'code': 'channel_not_wired',
          'message':
              'No macOS channel was injected — pass one to '
              'createMacosOcrPlatform.',
        },
      },
      timeout: timeout ?? const Duration(seconds: 30),
    );
  } else if (timeout == null) {
    wired = channel;
  } else {
    wired = MacosOcrChannel(invoke: channel.invoke, timeout: timeout);
  }
  return MacosOcrPlatform(channel: wired);
}

/// Registers the macOS implementation into the process-wide registry.
Future<void> registerWith({MacosOcrChannel? channel}) =>
    createMacosOcrPlatform(channel: channel).register();
