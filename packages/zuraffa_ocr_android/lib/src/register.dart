import 'package:zuraffa_ocr/zuraffa_ocr.dart';

import 'android_ocr_channel.dart';
import 'android_ocr_port.dart';

/// Builds the Android [OcrPort] over an injected [channel].
///
/// An injected [timeout] replaces the wired channel's timeout. Without a
/// channel every call surfaces the typed `channel_not_wired` failure.
OcrPort createAndroidOcrPort({AndroidOcrChannel? channel, Duration? timeout}) {
  final wired = channel == null
      ? AndroidOcrChannel(
          invoke: (_, __) async => {
            'error': {
              'code': 'channel_not_wired',
              'message':
                  'No Android channel was injected — pass one to '
                  'createAndroidOcrPort.',
            },
          },
        )
      : timeout == null
      ? channel
      : AndroidOcrChannel(invoke: channel.invoke, timeout: timeout);
  return AndroidOcrPort(channel: wired);
}
