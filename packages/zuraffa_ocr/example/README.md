# zuraffa_ocr Example

Offline, deterministic Flutter example exercising the **v8** `zuraffa_ocr` API
(`OcrRequest`, `OcrResult`, `OcrTextBlock`, `OcrService`, `OcrPort`,
`UnwiredOcrPort`, `PlatformOcrPort`, and `OcrModule`) wired to all sibling
federated packages via local relative `path:` dependencies.

## Setup & Verify

```bash
cd packages/zuraffa_ocr/example
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test --concurrency=2 test/example_verification_test.dart
```

Run the interactive app on a simulator or desktop target with:

```bash
flutter run
```

## Feature × Public Surface × Assertion Table

| REQ | Feature Area | Public Surface | Assertions |
| --- | ------------ | -------------- | ---------- |
| REQ-01 | Zorphy v3 OCR domain archetypes & 12 companions | `OcrRequest`, `OcrResult`, `OcrTextBlock` (`CopyWith`, `Fields`, `Lenses`, `MockData`) | Wire/JSON round-trip equality, `copyWith(language: null)` clearing, integer-to-double confidence JSON decoding, fields, lenses, `resolvePath`, mock data |
| REQ-02 | Service, ports, unwired fallback & module lifecycle | `OcrModule`, `OcrPort`, `UnwiredOcrPort`, `OcrService`, `PlatformOcrPort` | Typed `port_not_wired` failure, custom in-memory port, cancelled `ZfaContext` short-circuit, `OcrModule` start/stop idempotency, registry release |

> Note: `OcrRequest`, `OcrResult`, and `OcrTextBlock` use `@ZorphyValue()`, so
> Zorphy generates 4 companion types per parent (`CopyWith`, `Fields`, `Lenses`,
> `MockData`) — 12 companions total.

## Known Gaps & Workarounds

- [arrrrny/zuraffa_ocr#30](https://github.com/arrrrny/zuraffa_ocr/issues/30) —
  `flutter test` emits missing `default_package` warnings because
  `zuraffa_ocr_android`, `zuraffa_ocr_ios`, and `zuraffa_ocr_macos` do not
  declare `flutter.plugin.platforms` metadata matching
  `packages/zuraffa_ocr/pubspec.yaml`. Tracked in
  `.workarounds/federated-plugin-metadata/workaround.md`. All tests pass using
  explicit offline registration (`registerOcrPlatform` / `OcrModule(platform: ...)`).
