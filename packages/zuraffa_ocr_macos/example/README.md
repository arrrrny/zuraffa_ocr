# zuraffa_ocr_macos Example

Offline, deterministic pure-Dart example exercising `zuraffa_ocr_macos` with a
scripted fake Apple Vision channel.

## Setup & Verify

```bash
cd packages/zuraffa_ocr_macos/example
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run bin/zuraffa_ocr_macos_example.dart
```

## Feature × Public Surface × Assertion Table

| REQ | Feature Area | Public Surface | Assertions |
| --- | ------------ | -------------- | ---------- |
| REQ-07 | macOS Apple Vision adapter offline | `MacosOcrChannel`, `MacosOcrPlatform`, `createMacosOcrPlatform`, `registerWith` | No-channel `channel_not_wired`, full `mapVisionError` taxonomy + unknown code, scripted payload decode, `timeout` override preserves `channel.invoke`, `isAvailable == Platform.isMacOS`, `registerWith` + idempotent `dispose()` |

## Known Gaps & Workarounds

- [arrrrny/zuraffa_ocr#30](https://github.com/arrrrny/zuraffa_ocr/issues/30) —
  missing `flutter.plugin.platforms` metadata matching
  `zuraffa_ocr`'s `default_package` endorsement (only emits warnings when
  resolved by Flutter tooling; pure-Dart execution is unaffected).
