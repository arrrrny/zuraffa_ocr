---
schema_version: 1
repo: arrrrny/zuraffa_ocr
layout: federated-plugin
primary_package: zuraffa_ocr@8.0.0-dev.66
generated_from_commit: 877f44c
existing_example_status: missing
packages:
  - name: zuraffa_ocr
    path: packages/zuraffa_ocr
    kind: flutter
    example_dir: packages/zuraffa_ocr/example
    entrypoint: packages/zuraffa_ocr/example/lib/main.dart
  - name: zuraffa_ocr_platform_interface
    path: packages/zuraffa_ocr_platform_interface
    kind: dart
    example_dir: packages/zuraffa_ocr_platform_interface/example
    entrypoint: packages/zuraffa_ocr_platform_interface/example/bin/zuraffa_ocr_platform_interface_example.dart
  - name: zuraffa_ocr_android
    path: packages/zuraffa_ocr_android
    kind: dart
    example_dir: packages/zuraffa_ocr_android/example
    entrypoint: packages/zuraffa_ocr_android/example/bin/zuraffa_ocr_android_example.dart
  - name: zuraffa_ocr_ios
    path: packages/zuraffa_ocr_ios
    kind: dart
    example_dir: packages/zuraffa_ocr_ios/example
    entrypoint: packages/zuraffa_ocr_ios/example/bin/zuraffa_ocr_ios_example.dart
  - name: zuraffa_ocr_macos
    path: packages/zuraffa_ocr_macos
    kind: dart
    example_dir: packages/zuraffa_ocr_macos/example
    entrypoint: packages/zuraffa_ocr_macos/example/bin/zuraffa_ocr_macos_example.dart
total_requirements: 7
---

# Example Plan — zuraffa_ocr

## 1. Package Mission, Ecosystem Role & Repo Rules

- **Mission**: Typed OCR support for the Zuraffa ecosystem providing a Zorphy v3 domain (`OcrRequest`, `OcrResult`, `OcrTextBlock`), a federated platform interface over `ZfaPlatformPort`, and native ML Kit / Apple Vision adapters behind an injected platform channel.
- **Ecosystem role**: Federated Dart/Flutter plugin workspace (`zuraffa_ocr_workspace`, private root at `.`, version `8.0.0-dev.66`, Dart SDK `^3.13.0`). App-facing `zuraffa_ocr` (no `default_package` endorsements — the 3 OS adapters are intentionally pure-Dart) and the 3 OS adapters (`zuraffa_ocr_android`, `zuraffa_ocr_ios`, `zuraffa_ocr_macos`) depend on `zuraffa_ocr_platform_interface` and `zuraffa_core`. Workspace dev tools include `zuraffa_ci`, `zuraffa_codegen`, `zuraffa_mutation_gate`, and `zuraffa_mutation_test`.
- **Package & barrel inventory**:
  - `zuraffa_ocr` (`packages/zuraffa_ocr`) — barrel: `lib/zuraffa_ocr.dart` (8 primary symbols + 12 Zorphy companions across 3 parents).
  - `zuraffa_ocr_platform_interface` (`packages/zuraffa_ocr_platform_interface`) — barrel: `lib/zuraffa_ocr_platform_interface.dart` (15 primary symbols).
  - `zuraffa_ocr_android` (`packages/zuraffa_ocr_android`) — barrel: `lib/zuraffa_ocr_android.dart` (4 primary symbols).
  - `zuraffa_ocr_ios` (`packages/zuraffa_ocr_ios`) — barrel: `lib/zuraffa_ocr_ios.dart` (4 primary symbols).
  - `zuraffa_ocr_macos` (`packages/zuraffa_ocr_macos`) — barrel: `lib/zuraffa_ocr_macos.dart` (4 primary symbols).
  - CLI executables: none (`executables: []`, `bin_files: []` across all 5 packages).
- **Mandatory repo rules** (from `AGENTS.md` and `~/.agents/AGENTS.md`):
  - Zorphy/zfa CLI generation rule: `OcrRequest`, `OcrResult`, and `OcrTextBlock` are Zorphy v3 archetypes with `*.zorphy.dart` parts — scaffold via `zorphy create` / `zfa` and regenerate via `build_runner` / `zorphy build`; never hand-write `$Entity` specs or edit `*.zorphy.dart`.
  - Federated boundary rule: native errors normalize to typed `AppFailure` variants preserving the native code; raw exceptions never cross the port boundary.
  - Test concurrency cap: `flutter test --concurrency=2` and `dart test -j 2`.
  - Misfire & PR rules: stop on first misfire, file issue on `arrrrny/zuraffa` or `arrrrny/zuraffa_ocr`, work in `/tmp` clones, and let the forklift pool own PR merges.
  - Dependency bump rule: run `dart pub outdated` and file upgrade chores for held constraints before publishing.
  - Spelling rule: GitHub owner is `arrrrny` (exactly four `r`s).

## 2. Current Example Audit & Pub.dev Compliance Gap

> **COMPLETE EXAMPLE ABSENCE (0 Dart files in ALL sibling packages)**: Every `example/` directory in `zuraffa_ocr` (root `example/` plus all 5 `packages/*/example/`) contains **0 Dart files** and no `pubspec.yaml`. Worse, `packages/zuraffa_ocr/example/README.md` shows **stale/non-existent API calls** (`ZuraffaOcr.recognizeText(imagePath: ...)` and `ZuraffaOcr.isAvailable()`) that do not exist in the current `OcrService` / `OcrModule` / `OcrPort` v8 API surface.

| Check | Current State | Required Target | Gap? |
| ----- | ------------- | --------------- | ---- |
| Example directory location | Stub dirs only (0 Dart files in root `example/` and ALL 5 `packages/*/example/`) | Pub.dev-discoverable runnable `example/` inside each publishable package | **Yes (Critical)** |
| `example/pubspec.yaml` | Missing in root `example/` and all 5 `packages/*/example/` | `publish_to: none` + local `path:` dependency to working copy | **Yes** |
| `example/README.md` | Present as stubs; `packages/zuraffa_ocr/example/README.md` documents non-existent `ZuraffaOcr` static API | Accurate feature × surface × assertion table matching v8 `OcrService`/`OcrModule` + run commands | **Yes (Doc Drift)** |
| Entrypoint (`lib/main.dart` / `bin/*_example.dart`) | Missing in all 5 packages (0 lines) | Self-verifying runnable demo exiting non-zero on failure | **Yes** |
| Headless verification test (Flutter/plugins) | Missing in all 5 packages | `example/test/example_verification_test.dart` passing under `flutter test --concurrency=2` (and `dart run` for pure-Dart siblings) | **Yes** |
| Primary API coverage | **0 / 35** primary symbols across all 5 barrels (`0 / 8` app-facing, `0 / 15` platform interface, `0 / 12` across 3 OS adapters) | 100% of primary and Zorphy companion symbols | **Yes** |

### Federated Package Audit Table

| Publishable Package | Path | Example Dir | Current Dart Files | Barrels | How Exercised in Plan |
| ------------------- | ---- | ----------- | ------------------ | ------- | --------------------- |
| `zuraffa_ocr` | `packages/zuraffa_ocr` | `packages/zuraffa_ocr/example` | 0 | `zuraffa_ocr.dart` | Flutter app + `example_verification_test.dart` (`REQ-01`, `REQ-02`) |
| `zuraffa_ocr_platform_interface` | `packages/zuraffa_ocr_platform_interface` | `packages/zuraffa_ocr_platform_interface/example` | 0 | `zuraffa_ocr_platform_interface.dart` | Pure-Dart runnable script with fake `OcrChannelInvoke` (`REQ-03`, `REQ-04`) |
| `zuraffa_ocr_android` | `packages/zuraffa_ocr_android` | `packages/zuraffa_ocr_android/example` | 0 | `zuraffa_ocr_android.dart` | Pure-Dart runnable script with fake ML Kit `AndroidOcrChannel` (`REQ-05`) |
| `zuraffa_ocr_ios` | `packages/zuraffa_ocr_ios` | `packages/zuraffa_ocr_ios/example` | 0 | `zuraffa_ocr_ios.dart` | Pure-Dart runnable script with fake Vision `IosOcrChannel` (`REQ-06`) |
| `zuraffa_ocr_macos` | `packages/zuraffa_ocr_macos` | `packages/zuraffa_ocr_macos/example` | 0 | `zuraffa_ocr_macos.dart` | Pure-Dart runnable script with fake Vision `MacosOcrChannel` (`REQ-07`) |

## 3. Execution & Verification Harness

Exact commands `package-example-build` must run to bootstrap, analyze, format, and verify every package example offline and deterministically:

```bash
# App-facing primary pub.dev example
cd packages/zuraffa_ocr/example
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test --concurrency=2 test/example_verification_test.dart

# Platform interface + 3 pure-Dart OS adapters (offline fake channel invoke)
for pkg in zuraffa_ocr_platform_interface zuraffa_ocr_android zuraffa_ocr_ios zuraffa_ocr_macos; do
  cd "../../$pkg/example"
  dart pub get
  dart format --output=none --set-exit-if-changed .
  dart analyze --fatal-infos
  dart run "bin/${pkg}_example.dart"
done
```

- **Exit-code & output contract**: Prints `[PASS] REQ-XX: <title>` for each requirement, `[WORKAROUND arrrrny/<repo>#N]` or `[BLOCKED arrrrny/<repo>#N]` if an issue was filed, and ends with `ALL CHECKS PASSED` (exit 0). Any unexpected assertion failure exits non-zero.
- **Offline determinism strategy**:
  - All native OCR recognition calls are routed through injected fake `OcrChannelInvoke` closures returning scripted `OcrPlatformText` maps, error envelopes (`mlkit_model_missing`, `mlkit_no_text`, `user_cancelled`, `timeout`, `permission_denied`, `api_unavailable`, unknown codes), or delayed futures to test deadline cancellation.
  - Platform registration is reset cleanly via `resetOcrPlatformForTesting()` between checks so order never leaks.
  - No camera, image assets on external servers, or native ML Kit / Vision runtimes are required.

## 4. Exhaustive Requirements Matrix

| ID | Package / Barrel | Feature Area | Public Surface | Core Assertions | Status |
| -- | ---------------- | ------------ | -------------- | --------------- | ------ |
| REQ-01 | `zuraffa_ocr` / `zuraffa_ocr.dart` | Zorphy v3 OCR domain archetypes & companions | `OcrRequest`, `OcrResult`, `OcrTextBlock` (+ 12 companions) | Wire round-trip, `copyWith`, patch, mock data, lenses/fields & equality | PASS |
| REQ-02 | `zuraffa_ocr` / `zuraffa_ocr.dart` | Service, port abstraction, unwired fallback & module | `OcrModule`, `OcrPort`, `UnwiredOcrPort`, `OcrService`, `PlatformOcrPort` | `UnwiredOcrPort` returns typed failure; `OcrModule` start/stop + `PlatformOcrPort` delegates to registry | WORKAROUND(#30) |
| REQ-03 | `zuraffa_ocr_platform_interface` / `zuraffa_ocr_platform_interface.dart` | Platform contract, registry & unavailable fallback | `OcrPlatform`, `UnavailableOcrPlatform`, `ocrPlatformMissingCode`, `ocrPlatformRegistry`, `registerOcrPlatform`, `resetOcrPlatformForTesting`, `releaseOcrPlatform`, `disposeOcrPlatform` | Register, lookup, release, dispose, reset, missing code returned verbatim | PASS |
| REQ-04 | `zuraffa_ocr_platform_interface` / `zuraffa_ocr_platform_interface.dart` | Channel envelope, wire codec & native error mapping | `ChannelOcrPlatform`, `OcrChannelInvoke`, `OcrNativeErrorMapper`, `OcrPlatformTextBlock`, `OcrPlatformText`, `OcrWire`, `PlatformOcrEnvelope` | Wire encode/decode, `ZfaContext` cancel/timeout race, custom `OcrNativeErrorMapper` | PASS |
| REQ-05 | `zuraffa_ocr_android` / `zuraffa_ocr_android.dart` | Android ML Kit v2 adapter offline | `AndroidOcrChannel`, `AndroidOcrPlatform`, `createAndroidOcrPlatform`, `registerWith` | `mapMlKitError` taxonomy, default `channel_not_wired` failure, register/dispose idempotency | PASS |
| REQ-06 | `zuraffa_ocr_ios` / `zuraffa_ocr_ios.dart` | iOS Apple Vision adapter offline | `IosOcrChannel`, `IosOcrPlatform`, `createIosOcrPlatform`, `registerWith` | `mapVisionError` taxonomy, default `channel_not_wired` failure, register/dispose idempotency | PASS |
| REQ-07 | `zuraffa_ocr_macos` / `zuraffa_ocr_macos.dart` | macOS Apple Vision adapter offline | `MacosOcrChannel`, `MacosOcrPlatform`, `createMacosOcrPlatform`, `registerWith` | `mapVisionError` taxonomy, default `channel_not_wired` failure, register/dispose idempotency | PASS |

### REQ-01: Zorphy v3 OCR Domain Archetypes & Companions

- **Package & Barrel(s)**: `zuraffa_ocr` — `package:zuraffa_ocr/zuraffa_ocr.dart`
- **Target Example File(s)**: `packages/zuraffa_ocr/example/lib/main.dart`, `packages/zuraffa_ocr/example/test/example_verification_test.dart`
- **Public Surface Covered**: `OcrRequest`, `OcrResult`, `OcrTextBlock` (plus 12 Zorphy companions rolled up under these 3 parents)
- **Scenario to Implement**: Construct an `OcrRequest`, a multi-block `OcrResult` containing `OcrTextBlock` entries with bounding boxes/confidence, round-trip every archetype through JSON/wire codec, apply generated `Patch`, mutate with `copyWith`, inspect generated `Fields`/`Lenses`, and generate mock data fixtures.
- **Assertions Required**:
  - `OcrRequest`, `OcrResult`, and `OcrTextBlock` satisfy value equality after wire round-trip.
  - Nullable optional fields can be cleared or patched cleanly without mutating original instances.
  - Generated companion types compile directly from `*.zorphy.dart` parts with zero hand-written wrappers.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Check `OcrTextBlock` coordinate / confidence precision round-tripping across int/double JSON decoders.
  - Flag the stale `packages/zuraffa_ocr/example/README.md` showing non-existent `ZuraffaOcr.recognizeText(...)` and replace it with the real v8 API.

### REQ-02: `OcrService`, Ports, Unwired Fallback & `OcrModule` Lifecycle

- **Package & Barrel(s)**: `zuraffa_ocr` — `package:zuraffa_ocr/zuraffa_ocr.dart`
- **Target Example File(s)**: `packages/zuraffa_ocr/example/lib/main.dart`, `packages/zuraffa_ocr/example/test/example_verification_test.dart`
- **Public Surface Covered**: `OcrModule`, `OcrPort`, `UnwiredOcrPort`, `OcrService`, `PlatformOcrPort`
- **Scenario to Implement**: Run `OcrService` in three configurations: (1) over `UnwiredOcrPort`, (2) over a custom in-memory `OcrPort` implementation, and (3) over `PlatformOcrPort` wired via `OcrModule` backed by a registered fake `OcrPlatform`. Exercise `start()`, `recognize(...)`, error propagation, and idempotent `stop()`.
- **Assertions Required**:
  - `UnwiredOcrPort` returns a typed `Err(AppFailure)` on every call — never throws or dereferences null.
  - `PlatformOcrPort` converts `OcrPlatformText` / `OcrPlatformTextBlock` into Zorphy `OcrResult` / `OcrTextBlock` accurately.
  - `OcrModule.start()` / `stop()` manages lifecycle cleanly and passes ambient `ZfaContext` end to end.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Cancelled `ZfaContext` passed to `OcrService` must abort before touching the underlying `OcrPort`.
  - Verify `packages/zuraffa_ocr/example/pubspec.yaml` declares `publish_to: none` and `path: ../` (no committed `dependency_overrides` conflicts with workspace).

### REQ-03: Platform Interface Registry & Unavailable Fallback

- **Package & Barrel(s)**: `zuraffa_ocr_platform_interface` — `package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart`
- **Target Example File(s)**: `packages/zuraffa_ocr_platform_interface/example/bin/zuraffa_ocr_platform_interface_example.dart`
- **Public Surface Covered**: `OcrPlatform`, `UnavailableOcrPlatform`, `ocrPlatformMissingCode`, `ocrPlatformRegistry`, `registerOcrPlatform`, `resetOcrPlatformForTesting`, `releaseOcrPlatform`, `disposeOcrPlatform`
- **Scenario to Implement**: Verify initial fallback resolves to `UnavailableOcrPlatform` returning `ocrPlatformMissingCode`; register a fake `OcrPlatform` with `registerOcrPlatform`, inspect `ocrPlatformRegistry`, call `releaseOcrPlatform` with a non-matching instance (confirming it does NOT evict the active platform), call `disposeOcrPlatform`, and clean up with `resetOcrPlatformForTesting`.
- **Assertions Required**:
  - `UnavailableOcrPlatform` returns `Err(AppFailure)` whose `code` equals `ocrPlatformMissingCode`.
  - `releaseOcrPlatform` only releases the matching registered instance.
  - `resetOcrPlatformForTesting()` deterministically restores the default unavailable state.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Calling `disposeOcrPlatform()` twice must be idempotent and never throw.
  - Check whether `OcrPlatform.isAvailable` accurately reflects the registered fake implementation.

### REQ-04: Channel Envelope, Wire Codec & Native Error Mapping

- **Package & Barrel(s)**: `zuraffa_ocr_platform_interface` — `package:zuraffa_ocr_platform_interface/zuraffa_ocr_platform_interface.dart`
- **Target Example File(s)**: `packages/zuraffa_ocr_platform_interface/example/bin/zuraffa_ocr_platform_interface_example.dart`
- **Public Surface Covered**: `ChannelOcrPlatform`, `OcrChannelInvoke`, `OcrNativeErrorMapper`, `OcrPlatformTextBlock`, `OcrPlatformText`, `OcrWire`, `PlatformOcrEnvelope`
- **Scenario to Implement**: Build a `PlatformOcrEnvelope` and `ChannelOcrPlatform` over a scripted `OcrChannelInvoke` and custom `OcrNativeErrorMapper`: decode valid `OcrWire` payloads into `OcrPlatformText` / `OcrPlatformTextBlock`, test malformed payloads, test native error maps, test a pre-cancelled `ZfaContext`, and test a slow invoke exceeding the configured timeout.
- **Assertions Required**:
  - Valid `OcrWire` maps decode into exact `OcrPlatformText` and `OcrPlatformTextBlock` values.
  - Pre-cancelled `ZfaContext` never invokes `OcrChannelInvoke`.
  - Overrun timeout completes exactly once with retryable `TimeoutFailure` even if the delayed future resolves afterward.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Late-completing invoke after timeout must not cause an unhandled async exception or double completion.
  - Malformed channel return types (non-map, missing `blocks`, bad numeric types) must return typed `AppFailure`, never `TypeError`.

### REQ-05: Android ML Kit Text Recognition v2 Adapter Offline

- **Package & Barrel(s)**: `zuraffa_ocr_android` — `package:zuraffa_ocr_android/zuraffa_ocr_android.dart`
- **Target Example File(s)**: `packages/zuraffa_ocr_android/example/bin/zuraffa_ocr_android_example.dart`
- **Public Surface Covered**: `AndroidOcrChannel`, `AndroidOcrPlatform`, `createAndroidOcrPlatform`, `registerWith`
- **Scenario to Implement**: Exercise `createAndroidOcrPlatform()` with no channel (confirming `channel_not_wired`), with an injected `AndroidOcrChannel` returning scripted ML Kit payloads, and with `AndroidOcrChannel.mapMlKitError` across every error code (`user_cancelled`, `timeout`, `permission_denied`, `unauthenticated`, `api_unavailable`, `mlkit_model_missing`, `mlkit_no_text`, unknown code). Call `registerWith(channel: ...)` and idempotent `dispose()`.
- **Assertions Required**:
  - No-channel `createAndroidOcrPlatform()` produces typed `AppFailure` with code `'channel_not_wired'`.
  - Every ML Kit error code maps to the exact `AppFailure` subtype while preserving original `code`.
  - `registerWith` installs `AndroidOcrPlatform` into `ocrPlatformRegistry` and `dispose()` releases it once (`isDisposed == true`).
- **Battle-Test Probes (Likely Real Gaps)**:
  - Passing `timeout` override alongside a non-null `channel` to `createAndroidOcrPlatform` must preserve `channel.invoke` with the new timeout.
  - `AndroidOcrPlatform.isAvailable` checks `Platform.isAndroid`, so host macOS/Linux tests must verify the flag without crashing.

### REQ-06: iOS Apple Vision Adapter Offline

- **Package & Barrel(s)**: `zuraffa_ocr_ios` — `package:zuraffa_ocr_ios/zuraffa_ocr_ios.dart`
- **Target Example File(s)**: `packages/zuraffa_ocr_ios/example/bin/zuraffa_ocr_ios_example.dart`
- **Public Surface Covered**: `IosOcrChannel`, `IosOcrPlatform`, `createIosOcrPlatform`, `registerWith`
- **Scenario to Implement**: Exercise `createIosOcrPlatform()` with no channel (`channel_not_wired`), with an injected `IosOcrChannel` returning Vision recognition payloads, and across all codes in `IosOcrChannel.mapVisionError` plus unknown codes. Register via `registerWith(channel: ...)` and verify idempotent `dispose()`.
- **Assertions Required**:
  - No-channel `createIosOcrPlatform()` returns typed `channel_not_wired` `AppFailure`.
  - Every Vision error code maps cleanly and preserves `AppFailure.code`.
  - `registerWith` + `dispose()` updates and clears `ocrPlatformRegistry` cleanly.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Parity check between iOS and macOS `mapVisionError` taxonomies so codes do not silently drift.
  - `IosOcrPlatform.dispose()` called twice must be a safe no-op.

### REQ-07: macOS Apple Vision Adapter Offline

- **Package & Barrel(s)**: `zuraffa_ocr_macos` — `package:zuraffa_ocr_macos/zuraffa_ocr_macos.dart`
- **Target Example File(s)**: `packages/zuraffa_ocr_macos/example/bin/zuraffa_ocr_macos_example.dart`
- **Public Surface Covered**: `MacosOcrChannel`, `MacosOcrPlatform`, `createMacosOcrPlatform`, `registerWith`
- **Scenario to Implement**: Exercise `createMacosOcrPlatform()` with no channel (`channel_not_wired`), with an injected `MacosOcrChannel` returning Vision recognition payloads, and across all codes in `MacosOcrChannel.mapVisionError` plus unknown codes. Register via `registerWith(channel: ...)` and verify idempotent `dispose()`.
- **Assertions Required**:
  - No-channel `createMacosOcrPlatform()` returns typed `channel_not_wired` `AppFailure`.
  - `MacosOcrChannel.mapVisionError` maps known codes to typed `AppFailure` variants and keeps unknown codes verbatim as `UnexpectedFailure`.
  - `registerWith` + `dispose()` updates and clears `ocrPlatformRegistry` cleanly.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify `zuraffa_ocr_macos` behaves cleanly when `timeout` is customized through `createMacosOcrPlatform(channel: ..., timeout: ...)`.
  - Confirm pure-Dart execution with zero Flutter engine binding required.

## 5. Public API Coverage Accounting

| Package | Barrel | Total Symbols | Primary Symbols | Zorphy Companions (Parents) | Covered by REQs | Unaccounted |
| ------- | ------ | ------------- | --------------- | --------------------------- | --------------- | ----------- |
| `zuraffa_ocr` | `zuraffa_ocr.dart` | `20` | `8` | `12` (`3`: `OcrRequest`, `OcrResult`, `OcrTextBlock`) | `REQ-01`, `REQ-02` | `0` |
| `zuraffa_ocr_platform_interface` | `zuraffa_ocr_platform_interface.dart` | `15` | `15` | `0` (`0`) | `REQ-03`, `REQ-04` | `0` |
| `zuraffa_ocr_android` | `zuraffa_ocr_android.dart` | `4` | `4` | `0` (`0`) | `REQ-05` | `0` |
| `zuraffa_ocr_ios` | `zuraffa_ocr_ios.dart` | `4` | `4` | `0` (`0`) | `REQ-06` | `0` |
| `zuraffa_ocr_macos` | `zuraffa_ocr_macos.dart` | `4` | `4` | `0` (`0`) | `REQ-07` | `0` |

## 6. Gap & Workaround Log

Appended in real time by `package-example-build` whenever a real package or ecosystem misfire is discovered and filed via `/oracle-create-issue`.

| Req ID | Owning Repo | Misfire Summary | Issue (`/oracle-create-issue`) | Workaround / Status |
| ------ | ----------- | --------------- | ------------------------------ | ------------------- |
| REQ-02 | `arrrrny/zuraffa_ocr` | `flutter test` warned that `default_package` siblings (`zuraffa_ocr_android`, `zuraffa_ocr_ios`, `zuraffa_ocr_macos`) are not plugin packages (missing `flutter.plugin.platforms` metadata) | https://github.com/arrrrny/zuraffa_ocr/issues/30 | FIXED — removed the `default_package` endorsement from `packages/zuraffa_ocr/pubspec.yaml`; siblings remain pure-Dart adapters with registry runtime selection. Zero warnings. |
