# zuraffa_ocr

Typed OCR support for the Zuraffa ecosystem: a pure-Dart port, recognition lifecycle, and typed failures behind an injected platform channel with federated adapters.

Part of the [zuraffa_ocr](https://github.com/arrrrrny/zuraffa_ocr) federated monorepo, built on the
[Zuraffa](https://pub.dev/packages/zuraffa) framework.

## Use

```dart
final context = ZfaContext.root();
final service = OcrService(port: myPlatformPort);
final module = await service.compile(
    id: 'demo', bytes: moduleBytes, context: context);
final results = await service.call(
    id: 'demo', export: 'run', args: [OcrI32(1)], context: context);
await service.unload(id: 'demo', context: context);
```

Wire the platform adapter for the running platform first — e.g.
`createAndroidOcrPort(channel: ...)` from the adapter package — then
compose it into `OcrModule(port: port)` or pass it to `OcrService`.
Without a wired port every call surfaces the typed `port_not_wired`
failure.

## Develop

```bash
dart pub get
dart test
```
