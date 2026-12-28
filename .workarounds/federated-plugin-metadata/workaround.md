# Workaround: federated-plugin-metadata

## Issue

- https://github.com/arrrrny/zuraffa_ocr/issues/30

## Why (Misfire + Root Cause)

When running `flutter test --concurrency=2 test/example_verification_test.dart`
inside `packages/zuraffa_ocr/example`, Flutter's plugin resolver emits three
missing-plugin warnings:

- `Package zuraffa_ocr:android references zuraffa_ocr_android:android as the default plugin, but the package does not exist, or is not a plugin package.`
- `Package zuraffa_ocr:ios references zuraffa_ocr_ios:ios as the default plugin, but the package does not exist, or is not a plugin package.`
- `Package zuraffa_ocr:macos references zuraffa_ocr_macos:macos as the default plugin, but the package does not exist, or is not a plugin package.`

Root cause: `packages/zuraffa_ocr/pubspec.yaml` declares
`flutter.plugin.platforms.{android,ios,macos}.default_package`, while the three
sibling packages (`zuraffa_ocr_android`, `zuraffa_ocr_ios`,
`zuraffa_ocr_macos`) are pure-Dart packages without `flutter.plugin.platforms`
metadata.

## What Changed (Workaround)

- `packages/zuraffa_ocr/example/test/example_verification_test.dart` — registers
  fake platforms directly through `registerOcrPlatform(...)` / `OcrModule(platform: ...)`
  and tolerates the three non-fatal plugin-resolver warnings emitted by Flutter.
- `packages/zuraffa_ocr/example/README.md` — documents the known warnings and
  links issue #30.
- No package `lib/` or `pubspec.yaml` files were modified.

## Proper Implementation Plan

Either add matching `flutter.plugin.platforms` metadata (`implements: zuraffa_ocr`
with `dartPluginClass` or native plugin class) to `zuraffa_ocr_android`,
`zuraffa_ocr_ios`, and `zuraffa_ocr_macos`, or remove the `default_package`
endorsement block from `packages/zuraffa_ocr/pubspec.yaml`.

## Exit Criteria

- `https://github.com/arrrrny/zuraffa_ocr/issues/30` is closed.
- Running `flutter test --concurrency=2 test/example_verification_test.dart` in
  `packages/zuraffa_ocr/example` emits zero missing-plugin warnings.
- Remove this `.workarounds/federated-plugin-metadata/` entry and inline
  `WORKAROUND(...)` markers via `/skill:workaround-whole federated-plugin-metadata`.
