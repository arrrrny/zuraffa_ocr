# zuraffa_ocr

Typed OCR support for the Zuraffa ecosystem: a Zorphy v3 OCR domain
(`OcrRequest` / `OcrResult` / `OcrTextBlock`), `OcrService.recognize` over the
federated `OcrPlatform`, and `OcrModule` for the bootstrap lifecycle.

Part of the [zuraffa_ocr](https://github.com/arrrrny/zuraffa_ocr) federated monorepo, built on the
[Zuraffa](https://pub.dev/packages/zuraffa) framework.

## Use

```dart
final context = ZfaContext.root();
final module = OcrModule(); // or OcrModule(platform: myPlatform)
await module.start(context);

final result = await module.service!.recognize(
  OcrRequest(imageBytes: imageBytes, languages: const ['en-US'], fast: false),
  context: context,
);

await module.stop(); // disposes the platform port and resets the registry
```

Wire the platform adapter for the running platform first (`registerWith()`
from `zuraffa_ocr_android`, `zuraffa_ocr_ios` or `zuraffa_ocr_macos`).
Without a wired platform every call surfaces the typed
`platform_missing_plugin` failure.

## Develop

```bash
dart pub get
dart test
```
