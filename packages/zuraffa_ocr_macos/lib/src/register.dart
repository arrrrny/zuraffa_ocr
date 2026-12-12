import 'package:zuraffa_ocr/zuraffa_ocr.dart';

import 'macos_ocr_channel.dart';
import 'macos_ocr_port.dart';

/// Builds the macOS [OcrPort] over an injected [channel].
///
/// An injected [timeout] replaces the wired channel's timeout. Without a
/// channel every call surfaces the typed `channel_not_wired` failure.
OcrPort createMacosOcrPort({MacosOcrChannel? channel, Duration? timeout}) {
  final wired = channel == null
      ? MacosOcrChannel(
          invoke: (_, __) async => {
            'error': {
              'code': 'channel_not_wired',
              'message':
                  'No macOS channel was injected — pass one to '
                  'createMacosOcrPort.',
            },
          },
        )
      : timeout == null
      ? channel
      : MacosOcrChannel(invoke: channel.invoke, timeout: timeout);
  return MacosOcrPort(channel: wired);
}
