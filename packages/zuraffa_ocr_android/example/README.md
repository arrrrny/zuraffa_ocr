# zuraffa_ocr_android Example

Offline, deterministic pure-Dart example exercising `zuraffa_ocr_android` with a
scripted fake ML Kit channel.

## Setup & Verify

```bash
cd packages/zuraffa_ocr_android/example
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run bin/zuraffa_ocr_android_example.dart
```

## Feature × Public Surface × Assertion Table

| REQ | Feature Area | Public Surface | Assertions |
| --- | ------------ | -------------- | ---------- |
| REQ-05 | Android ML Kit v2 adapter offline | `AndroidOcrChannel`, `AndroidOcrPlatform`, `createAndroidOcrPlatform`, `registerWith` | No-channel `channel_not_wired`, full `mapMlKitError` taxonomy + unknown code, scripted payload decode, `timeout` override preserves `channel.invoke`, `isAvailable == Platform.isAndroid`, `registerWith` + idempotent `dispose()` |

## Known Gaps & Workarounds

- [arrrrny/zuraffa_ocr#30](https://github.com/arrrrny/zuraffa_ocr/issues/30) —
  missing `flutter.plugin.platforms` metadata matching
  `zuraffa_ocr`'s `default_package` endorsement (only emits warnings when
  resolved by Flutter tooling; pure-Dart execution is unaffected).
