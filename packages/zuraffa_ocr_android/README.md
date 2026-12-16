# zuraffa_ocr_android

Android implementation of the federated OCR platform interface in the
[zuraffa_ocr](https://github.com/arrrrny/zuraffa_ocr) monorepo: ML Kit Text
Recognition v2 over an injected platform channel, honoring `ZfaContext`.

The channel transport is injected — no Flutter plugin boilerplate, no
native code in this repo. The consuming app (or a native shell) supplies
the `OcrChannelInvoke` seam:

```dart
import 'package:zuraffa_ocr_android/zuraffa_ocr_android.dart';

Future<void> register() async {
  await registerWith(
    channel: AndroidOcrChannel(
      invoke: (method, args) => nativeBridge.call(method, args),
    ),
  );
}
```

Without an injected channel every call surfaces the typed
`channel_not_wired` failure instead of hanging. The ML Kit taxonomy maps a
missing model to a retryable failure, no-text to a typed not-found, and keeps
unknown native codes.

## Develop

```bash
dart pub get
dart test
```
