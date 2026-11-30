This page turns the static five-package layout into a **running dependency graph inside your own app**. By the end you will have added the app-facing package plus exactly one platform adapter, supplied the transport seam that this repository deliberately does not ship, registered both sides onto `GetIt` in the correct order, and verified the wiring by resolving a real `OcrService`. Everything here is the production counterpart of the in-memory recording port you used in [Quick Start: From Clone to First Compiled Module](2-quick-start-from-clone-to-first-compiled-module): same four-operation contract, but now the calls leave Dart and cross a platform boundary.

Sources: [zuraffa_ocr.dart](packages/zuraffa_ocr/lib/zuraffa_ocr.dart#L1-L13) [README.md](packages/zuraffa_ocr/README.md#L8-L22)

## What "Installing" Means in This Monorepo

Installation is not one dependency — it is a **two-package decision plus one transitive core**. The app package `zuraffa_ocr` owns the contract and the facade but contains no platform code, so it can never satisfy a call on its own. The adapter package for your running platform supplies the `OcrPort` implementation, and it declares the shared envelope core as its own dependency, which means `zuraffa_ocr_platform` arrives automatically and you never add it by hand.

Sources: [pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L11-L12) [pubspec.yaml](packages/zuraffa_ocr_android/pubspec.yaml#L11-L14) [pubspec.yaml](packages/zuraffa_ocr_platform/pubspec.yaml#L11-L13)

| Package | Do you add it? | Reason |
| --- | --- | --- |
| `zuraffa_ocr` | **Always** | Provides `OcrPort`, `OcrService`, typed failures, and `registerOcrDependencies` |
| `zuraffa_ocr_android` / `_ios` / `_macos` | **Exactly one** — the running platform | Provides the concrete `OcrPort`, channel, typed exception, and `register…OcrDependencies` |
| `zuraffa_ocr_platform` | No — transitive | Shared channel envelope; pulled in by whichever adapter you add |
| `zuraffa` | Yes, if your wiring code names `GetIt` | Every registration function takes a `GetIt` and the snippets import `package:zuraffa/zuraffa.dart` |
| The other two adapters | Never | Depending on an adapter for a platform you do not run is a layering violation |

Sources: [README.md](README.md#L21-L29) [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L1-L6) [pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L21-L24)

One version rule governs all of it: the fleet is **mono-versioned**, and every package currently reads `version: 7.6.1` with in-family constraints written as `^7.6.1`. Pin the app package and the adapter to the *same* version so the resolver collapses the in-family constraints onto a single release instead of two.

Sources: [pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L5-L12) [PUBLISH.md](PUBLISH.md#L37-L39)

## Step 1 — Add the App Package and One Adapter

Add both packages to your application's `pubspec.yaml`. The `dart pub add` form and the explicit block below are equivalent; the explicit block is shown because it makes the mono-version pin visible and reviewable.

```bash
dart pub add zuraffa_ocr:^7.6.1 zuraffa_ocr_android:^7.6.1 zuraffa:^7.6.1
```

```yaml
dependencies:
  zuraffa: ^7.6.1            # your wiring code imports GetIt from here
  zuraffa_ocr: ^7.6.1        # OcrPort, OcrService, registerOcrDependencies
  zuraffa_ocr_android: ^7.6.1  # AndroidOcrPort, AndroidOcrChannel, registerAndroidOcrDependencies
  # zuraffa_ocr_platform arrives transitively via the adapter — do not add it
```

Then resolve once. Note that `pubspec.lock` is git-ignored in this repository, so resolution is per-machine and the resolved versions are what your build actually runs against.

Sources: [pubspec.yaml](packages/zuraffa_ocr_android/pubspec.yaml#L1-L21) [.gitignore](.gitignore#L1-L5)

## Step 2 — Pick the Adapter for the Running Platform

The three adapters are **structurally identical**: the same four files, the same registration signature, the same recoverable-code set. Only the names change. That uniformity is what lets you write platform-branching wiring code without learning three APIs.

| Platform | Import | Registration function | Channel class | Typed exception |
| --- | --- | --- | --- | --- |
| Android | `package:zuraffa_ocr_android/zuraffa_ocr_android.dart` | `registerAndroidOcrDependencies` | `AndroidOcrChannel` | `AndroidOcrException` |
| iOS | `package:zuraffa_ocr_ios/zuraffa_ocr_ios.dart` | `registerIosOcrDependencies` | `IosOcrChannel` | `IosOcrException` |
| macOS | `package:zuraffa_ocr_macos/zuraffa_ocr_macos.dart` | `registerMacosOcrDependencies` | `MacosOcrChannel` | `MacosOcrException` |

Sources: [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L12-L16) [register.dart](packages/zuraffa_ocr_ios/lib/src/register.dart#L12-L16) [register.dart](packages/zuraffa_ocr_macos/lib/src/register.dart#L12-L16)

All three adapters also classify failures identically — `user_cancelled`, `api_unavailable`, `not_supported`, and `timeout` are recoverable; everything else, including unknown native codes, is preserved verbatim and marked non-recoverable. You can therefore write one `catch` strategy across platforms.

Sources: [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L9-L16) [ios_ocr_channel.dart](packages/zuraffa_ocr_ios/lib/src/ios_ocr_channel.dart#L9-L16) [macos_ocr_channel.dart](packages/zuraffa_ocr_macos/lib/src/macos_ocr_channel.dart#L9-L16)

## Step 3 — Supply the Transport Seam (the One Thing You Must Write)

This repository ships **no native code and no Flutter plugin boilerplate**. The actual channel call is an injected seam typed as `ChannelInvoke` — a function from a method name and an argument map to a result — and the consuming app or a native shell is responsible for providing it. This is the single mandatory piece of glue in the whole installation, and it is the reason the packages are pure Dart and testable offline.

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L3-L8) [README.md](packages/zuraffa_ocr_android/README.md#L8-L10)

| | Before (recording port) | After (wired adapter) |
| --- | --- | --- |
| What satisfies `OcrPort` | Your in-memory `RecordingPort` class | `AndroidOcrPort` / `IosOcrPort` / `MacosOcrPort` from the adapter |
| Where calls go | Nowhere — they are appended to a list | Through `ChannelInvoke` into the platform bridge |
| Failures you see | Only lifecycle guards (`not_compiled`, `already_compiled`) | Typed native failures plus `channel_not_wired`, `timeout`, `malformed_response` |
| Registration call | `OcrService(port: RecordingPort())` or `registerOcrDependencies(getIt, port: …)` | `registerAndroidOcrDependencies(getIt, channel: …)` then `registerOcrDependencies(getIt)` |

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L8-L40) [README.md](packages/zuraffa_ocr_android/README.md#L12-L27)

## Step 4 — Register in Dependency Order

Registration has a **direction**: the adapter registers the `OcrPort`, and the core registers the `OcrService` that looks that port up. Because `registerOcrDependencies` uses a lazy singleton, the lookup runs at first *resolution* — but registering the adapter first keeps the intent obvious and removes any ordering ambiguity in larger apps.

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L101-L120) [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L32-L34)

The diagram below traces one full wiring pass, from your `main()` down to the port that the service ends up holding. Read it top-to-bottom: the first two arrows register, the last four resolve.

```mermaid
sequenceDiagram
    participant App
    participant Adapter as registerAndroidOcrDependencies
    participant GetIt
    participant Core as registerOcrDependencies
    participant Service as OcrService
    App->>Adapter: register(getIt, channel: AndroidOcrChannel(invoke))
    Adapter->>GetIt: registerLazySingleton<OcrPort>(AndroidOcrPort)
    App->>Core: register(getIt)
    Core->>GetIt: registerLazySingleton<OcrService>(factory)
    App->>GetIt: getIt<OcrService>() — first resolve
    GetIt->>Core: run factory
    Core->>GetIt: isRegistered<OcrPort>() → getIt<OcrPort>()
    GetIt-->>Core: AndroidOcrPort(channel)
    Core-->>App: OcrService(port: AndroidOcrPort)
```

```dart
import 'package:zuraffa/zuraffa.dart';
import 'package:zuraffa_ocr/zuraffa_ocr.dart';
import 'package:zuraffa_ocr_android/zuraffa_ocr_android.dart';

Future<void> main() async {
  final getIt = GetIt.instance;

  // 1 — adapter first: binds OcrPort over the injected transport.
  registerAndroidOcrDependencies(
    getIt,
    channel: AndroidOcrChannel(
      invoke: (method, args) => nativeBridge.call(method, args),
    ),
  );

  // 2 — then the facade: OcrService picks up the OcrPort registered above.
  registerOcrDependencies(getIt);

  // 3 — resolve and use.
  final service = getIt<OcrService>();
  print(await service.supported());
}
```

`nativeBridge` in that snippet is *your* object — the adapter packages ship no native implementation, so whatever you use to reach the host platform (a `MethodChannel`, an FFI call, a shell RPC) is what belongs there.

Sources: [README.md](packages/zuraffa_ocr_android/README.md#L12-L24) [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L107-L119)

## Step 5 — Verify the Wiring

Verification is deliberately cheap: resolve the service and ask one question. If the port is wired, `supported()` crosses the channel and returns a boolean; if it is not, you get a typed failure naming exactly which seam is missing rather than a null dereference or a hang.

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L109-L131) [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L70-L84)

| Failure code | Raised when | Fix |
| --- | --- | --- |
| `port_not_wired` | `OcrService` resolved with no `OcrPort` registered | Register the platform adapter, or pass `port:` to `registerOcrDependencies` |
| `channel_not_wired` | Adapter registered but no `channel:` was injected | Pass a `ChannelInvoke` into `register…OcrDependencies` |
| `timeout` | The injected call exceeded the channel's window (recoverable) | Raise `timeout:` on the registration, or make the native call faster |
| `malformed_response` | The native call returned a non-map, or `invoke` carried no value list | Fix the native side's payload shape |

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L66-L98) [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L17-L25) [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L48-L55)

## Tuning the Wired Channel

Both registration functions accept the same two optional parameters, and their defaults are safe: omit the channel and you get a typed stub instead of a crash; omit the timeout and the channel's own default applies.

| Parameter | Type | Default behaviour | Effect when supplied |
| --- | --- | --- | --- |
| `channel` | `AndroidOcrChannel?` (platform-specific) | A stub channel whose every call throws `channel_not_wired` | The real transport; the port is built over it |
| `timeout` | `Duration?` | `null` → the channel is registered as-is, keeping its own default of 30 seconds | The channel is re-wrapped with your `Duration`, preserving the injected `invoke` |

Sources: [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L12-L34) [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L18-L24)

## Wiring Inside the Monorepo (Local Development)

When you are developing against a checkout rather than pub.dev, sibling packages can be redirected with `dependency_overrides` using `path:`. These overrides are **dev-only and never published** — the repository's own dev-setup script is a no-op precisely because in-family dependencies are hosted constraints, so nothing needs converting back after a release.

Sources: [restore_dev_setup.sh](scripts/restore_dev_setup.sh#L3-L7) [PUBLISH.md](PUBLISH.md#L31-L35)

## Troubleshooting

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| Resolver picks two different in-family versions | App package and adapter pinned to different versions | Pin both to the same mono-version (`7.6.1`) |
| `port_not_wired` on first `supported()` | Adapter registration missing or registered after first resolve | Register the adapter before resolving `OcrService` |
| `channel_not_wired` on a real device | `channel:` omitted | Inject a `ChannelInvoke` that reaches your native bridge |
| Analyzer flags `depend_on_referenced_packages` on the `zuraffa` import | `zuraffa` is only transitive via `zuraffa_ocr` | Declare `zuraffa` explicitly in your `pubspec.yaml` |
| `xml` version conflict after installing from pub.dev | `dependency_overrides` are stripped at publish time, so the repo's `xml: 7.1.0` pin does not reach consumers | Add the override in your own application if a transitive `minio` pulls `xml 6.x` |
| Sibling package fails a publish dry-run | Its hosted in-family dependency is not on pub.dev yet | Publish in dependency order — covered in [Publish Ordering, Hosted In-Family Dependencies, and Dry-Run Gating](18-publish-ordering-hosted-in-family-dependencies-and-dry-run-gating) |

Sources: [PUBLISH.md](PUBLISH.md#L19-L35) [pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L26-L29) [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L1-L2)

## Where to Go Next

With the package installed and an adapter wired, continue in this order:

- [Running the Suite Offline with `dart test`](5-running-the-suite-offline-with-dart-test) — prove the installed graph still tests green offline, including the concurrency cap.
- [The Ocr Port Contract and the Compile-Invoke-Unload Lifecycle](6-the-ocr-port-contract-and-the-compile-invoke-unload-lifecycle) — the four operations your adapter now serves.
- [Ocr Service Facade: Module Registry, Lifecycle Guards, and DI Registration](7-ocr-service-facade-module-registry-lifecycle-guards-and-di-registration) — exactly what `registerOcrDependencies` built for you.
- [The Shared Channel Envelope: Timeouts, Payload Validation, and Error Mapping](10-the-shared-channel-envelope-timeouts-payload-validation-and-error-mapping) — what happens inside every `channel.call`.
- [Adapter Anatomy: Channel, Port, Exception, and Registration Seams](11-adapter-anatomy-channel-port-exception-and-registration-seams) — the four files you just installed, in detail.
- [Injecting the Transport Seam and Extending Hooks for a New Platform](12-injecting-the-transport-seam-and-extending-hooks-for-a-new-platform) — when `nativeBridge` is not enough.
- [Failure-Code Reference: port_not_wired, channel_not_wired, timeout, malformed_response](24-failure-code-reference-port_not_wired-channel_not_wired-timeout-malformed_response) — the full table behind Step 5.