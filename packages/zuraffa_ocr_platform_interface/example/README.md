# zuraffa_ocr_platform_interface Example

Offline, deterministic pure-Dart example exercising every exported symbol of
`zuraffa_ocr_platform_interface` via a scripted fake `OcrChannelInvoke`.

## Setup & Verify

```bash
cd packages/zuraffa_ocr_platform_interface/example
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run bin/zuraffa_ocr_platform_interface_example.dart
```

## Feature × Public Surface × Assertion Table

| REQ | Feature Area | Public Surface | Assertions |
| --- | ------------ | -------------- | ---------- |
| REQ-03 | Platform contract, registry & unavailable fallback | `OcrPlatform`, `UnavailableOcrPlatform`, `ocrPlatformMissingCode`, `ocrPlatformRegistry`, `registerOcrPlatform`, `resetOcrPlatformForTesting`, `releaseOcrPlatform`, `disposeOcrPlatform` | Default unavailable fallback code, token impostor rejection, register/lookup/non-matching release/matching release, reset, idempotent dispose |
| REQ-04 | Channel envelope, wire codec & native error mapping | `ChannelOcrPlatform`, `OcrChannelInvoke`, `OcrNativeErrorMapper`, `OcrPlatformTextBlock`, `OcrPlatformText`, `OcrWire`, `PlatformOcrEnvelope` | Valid wire decode & clamping, malformed payloads (`malformed_response`), custom error mapper + fallthrough, cancelled `ZfaContext`, timeout race with late completion |

## Known Gaps & Workarounds

None recorded yet.
