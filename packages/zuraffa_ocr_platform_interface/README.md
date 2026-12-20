# zuraffa_ocr_platform_interface

The endorsed federated platform interface for OCR in the zuraffa_ocr family:

- `OcrPlatform` — the OS contract over `ZfaPlatformPort` (`isAvailable`,
  `register`, `recognize`, `dispose`);
- `ZfaPlatformPortRegistry` slot and helpers (`ocrPlatform`,
  `registerOcrPlatform`, `resetOcrPlatformForTesting`);
- `PlatformOcrEnvelope` — the shared channel envelope over
  `ZfaPlatformCallGuard`, so every call honors `ZfaContext` at both ends and
  maps native errors through the adapter taxonomy;
- `OcrWire` — the method names and payload keys both sides of the channel use;
- `ChannelOcrPlatform` — the recognize half each OS adapter reuses.

Part of the [zuraffa_ocr](https://github.com/arrrrny/zuraffa_ocr) federated monorepo.

## Develop

```bash
dart pub get
dart test
```
