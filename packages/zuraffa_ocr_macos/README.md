# zuraffa_ocr_macos

macOS implementation of the federated OCR platform interface in the
[zuraffa_ocr](https://github.com/arrrrny/zuraffa_ocr) monorepo: Apple Vision
text recognition over an injected platform channel, honoring `ZfaContext`.

The channel transport is injected — no Flutter plugin boilerplate, no
native code in this repo. The consuming app (or a native shell) supplies
the `OcrChannelInvoke` seam:

```dart
import 'package:zuraffa_ocr_macos/zuraffa_ocr_macos.dart';

Future<void> register() async {
  await registerWith(
    channel: MacosOcrChannel(
      invoke: (method, args) => nativeBridge.call(method, args),
    ),
  );
}
```

Without an injected channel every call surfaces the typed
`channel_not_wired` failure instead of hanging. The Vision taxonomy maps
no-text to a typed not-found, request failures to non-retryable failures
keeping the native code, and an unavailable service to a retryable one.

## Develop

```bash
dart pub get
dart test
```
