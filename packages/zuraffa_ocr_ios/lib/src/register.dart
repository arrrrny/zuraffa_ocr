import 'package:zuraffa_ocr/zuraffa_ocr.dart';

import 'ios_ocr_channel.dart';
import 'ios_ocr_port.dart';

/// Builds the iOS [OcrPort] over an injected [channel].
///
/// An injected [timeout] replaces the wired channel's timeout. Without a
/// channel every call surfaces the typed `channel_not_wired` failure.
OcrPort createIosOcrPort({IosOcrChannel? channel, Duration? timeout}) {
  final wired = channel == null
      ? IosOcrChannel(
          invoke: (_, __) async => {
            'error': {
              'code': 'channel_not_wired',
              'message':
                  'No iOS channel was injected — pass one to '
                  'createIosOcrPort.',
            },
          },
        )
      : timeout == null
      ? channel
      : IosOcrChannel(invoke: channel.invoke, timeout: timeout);
  return IosOcrPort(channel: wired);
}
