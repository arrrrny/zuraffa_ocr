import 'ios_ocr_channel.dart';
import 'ios_ocr_platform.dart';

/// Builds the iOS [IosOcrPlatform] over an injected [channel].
///
/// Without a channel every call surfaces the typed `channel_not_wired`
/// failure instead of a null dereference.
IosOcrPlatform createIosOcrPlatform({
  IosOcrChannel? channel,
  Duration? timeout,
}) {
  final IosOcrChannel wired;
  if (channel == null) {
    wired = IosOcrChannel(
      invoke: (_, _) async => {
        'error': {
          'code': 'channel_not_wired',
          'message':
              'No iOS channel was injected — pass one to createIosOcrPlatform.',
        },
      },
      timeout: timeout ?? const Duration(seconds: 30),
    );
  } else if (timeout == null) {
    wired = channel;
  } else {
    wired = IosOcrChannel(invoke: channel.invoke, timeout: timeout);
  }
  return IosOcrPlatform(channel: wired);
}

/// Registers the iOS implementation into the process-wide registry.
Future<void> registerWith({IosOcrChannel? channel}) =>
    createIosOcrPlatform(channel: channel).register();
