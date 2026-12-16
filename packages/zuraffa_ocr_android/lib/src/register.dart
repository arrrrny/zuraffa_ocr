import 'android_ocr_channel.dart';
import 'android_ocr_platform.dart';

/// Builds the Android [AndroidOcrPlatform] over an injected [channel].
///
/// Without a channel every call surfaces the typed `channel_not_wired`
/// failure instead of a null dereference.
AndroidOcrPlatform createAndroidOcrPlatform({
  AndroidOcrChannel? channel,
  Duration? timeout,
}) {
  final AndroidOcrChannel wired;
  if (channel == null) {
    wired = AndroidOcrChannel(
      invoke: (_, _) async => {
        'error': {
          'code': 'channel_not_wired',
          'message':
              'No Android channel was injected — pass one to '
              'createAndroidOcrPlatform.',
        },
      },
      timeout: timeout ?? const Duration(seconds: 30),
    );
  } else if (timeout == null) {
    wired = channel;
  } else {
    wired = AndroidOcrChannel(invoke: channel.invoke, timeout: timeout);
  }
  return AndroidOcrPlatform(channel: wired);
}

/// Registers the Android implementation into the process-wide registry.
Future<void> registerWith({AndroidOcrChannel? channel}) =>
    createAndroidOcrPlatform(channel: channel).register();
