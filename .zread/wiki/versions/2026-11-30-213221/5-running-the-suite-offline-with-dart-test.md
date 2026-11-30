Every test in this monorepo runs **entirely offline** — no Android device, no iOS simulator, no macOS native runtime, and no network access required. This is not a convenience; it is an architectural guarantee. The `OcrPort` contract injects its transport behind a single `ChannelInvoke` function type, so tests substitute in-memory closures that return canned maps, throw typed exceptions, or hang past a timeout. The result is a suite that exercises the full compile-invoke-unload lifecycle, the value codec, the envelope error taxonomy, and the DI wiring guards — all in pure Dart on the host machine. This page walks you through the commands, the per-package layout, the concurrency cap, and the test patterns that make offline execution possible.

Sources: [ocr_port.dart](packages/zuraffa_ocr/lib/src/ocr_port.dart#L6-L9), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L5-L8)

## The Offline Execution Model

The architecture that enables offline testing rests on a single seam: the `ChannelInvoke` typedef. Every platform adapter — Android, iOS, macOS — constructs its channel by passing an `invoke` closure into the shared `PlatformOcrEnvelope`. In production, that closure calls native code via a platform channel. In tests, that closure is a plain Dart function returning a `Map<String, Object?>`. The envelope, the port, and the service facade are all unaware of the difference.

```mermaid
flowchart LR
    subgraph Test["Test File (Pure Dart)"]
        FakeInvoke["Inline invoke closure<br/>(returns Map or throws)"]
        FakeChannel["Fake Channel<br/>(AndroidOcrChannel, etc.)"]
        FakePort["Fake Port<br/>(_RecordingPort)"]
        Envelope["PlatformOcrEnvelope"]
        Service["OcrService"]
    end

    FakeInvoke --> FakeChannel
    FakeChannel --> Envelope
    Envelope --> FakePort
    FakePort --> Service

    subgraph Production["Production (not exercised in tests)"]
        NativeInvoke["Native platform channel"]
        RealChannel["Real Channel"]
    end

    NativeInvoke -.->|"replaced by"| FakeInvoke
    RealChannel -.->|"replaced by"| FakeChannel
```

The diagram above shows the substitution: the test replaces the native invoke closure and the real channel with in-memory equivalents, while the envelope, port, and service layers remain the **exact same production code**. Nothing is mocked at the Dart class level — only the transport function is swapped.

Sources: [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L18-L24), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L39-L52)

## Per-Package Test Layout

The monorepo contains five packages, each with its own `test/` directory and its own `pubspec.lock`. You run `dart test` **from inside each package directory**, not from the repository root. The table below maps every package to its test files and the architectural layer each file exercises.

| Package | Test File(s) | Layer Under Test | Key Patterns |
|---|---|---|---|
| `zuraffa_ocr` | `ocr_service_test.dart`, `ocr_value_test.dart` | Service facade, value codec, DI registration | Recording port, lifecycle guards, round-trip encode/decode |
| `zuraffa_ocr_platform` | `platform_ocr_envelope_test.dart` | Shared channel envelope | Success decode, native error mapping, timeout, malformed response, typed pass-through |
| `zuraffa_ocr_android` | `android_ocr_adapter_test.dart` | Android adapter over fake channel | Success, taxonomy, timeout, unwired registration |
| `zuraffa_ocr_ios` | `ios_ocr_adapter_test.dart` | iOS adapter over fake channel | Success, taxonomy, timeout, unwired registration |
| `zuraffa_ocr_macos` | `macos_ocr_adapter_test.dart` | macOS adapter over fake channel | Success, taxonomy, timeout, unwired registration |

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L1-L2), [ocr_value_test.dart](packages/zuraffa_ocr/test/ocr_value_test.dart#L1-L2), [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L1-L2), [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L1-L3), [ios_ocr_adapter_test.dart](packages/zuraffa_ocr_ios/test/ios_ocr_adapter_test.dart#L1-L3), [macos_ocr_adapter_test.dart](packages/zuraffa_ocr_macos/test/macos_ocr_adapter_test.dart#L1-L3)

## Step-by-Step: Running the Suite

The workflow is identical for every package. You navigate into the package directory, resolve dependencies (if not already resolved), and invoke `dart test` with the mandatory concurrency cap.

```mermaid
flowchart TD
    A["cd packages/zuraffa_ocr"] --> B{"pubspec.lock<br/>present?"}
    B -->|"Yes"| D["dart test -j 2"]
    B -->|"No"| C["dart pub get"]
    C --> D
    D --> E{"All tests pass?"}
    E -->|"Yes"| F["Proceed to next package"]
    E -->|"No"| G["Read failure output<br/>Identify typed failure code"]
    G --> H["Fix or file issue<br/>(see Misfire Protocol)"]
    H --> D
```

### Step 1 — Navigate to the package

Each package is self-contained with its own `pubspec.yaml`, `pubspec.lock`, and `test/` directory. The `.gitignore` at the repository root lists `pubspec.lock`, but the lock files are present in the working tree — they are what guarantee reproducible offline resolution.

```bash
cd packages/zuraffa_ocr
```

Sources: [pubspec.lock](packages/zuraffa_ocr/pubspec.lock#L1-L3), [.gitignore](.gitignore#L1-L6)

### Step 2 — Resolve dependencies (first run only)

If the `.dart_tool/` directory is absent (e.g., after a fresh clone), run `dart pub get` once. The lock file pins every transitive dependency, so this step is deterministic and does not require network access beyond the initial fetch.

```bash
dart pub get
```

Sources: [pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L8-L16), [pubspec.lock](packages/zuraffa_ocr/pubspec.lock#L1-L3)

### Step 3 — Run the tests with the concurrency cap

The fleet rule in `AGENTS.md` mandates a concurrency cap of **2** for all test invocations. An un-capped `flutter test` fan once starved the shared host (load 260; `arrrrny/forklift#176`). For `dart test`, the flag is `-j 2`:

```bash
dart test -j 2
```

There is **no `dart_test.yaml`** in this repository — the concurrency setting is not persisted in a config file, so the flag must be passed **every time**. If you omit it, the test runner defaults to the number of CPU cores, which violates the fleet guard.

Sources: [AGENTS.md](AGENTS.md#L153-L173)

### Step 4 — Repeat for each package

Run the same three commands inside each of the five package directories. The full sequence from the repository root:

```bash
for pkg in zuraffa_ocr zuraffa_ocr_platform zuraffa_ocr_android zuraffa_ocr_ios zuraffa_ocr_macos; do
    echo "=== Testing $pkg ==="
    cd "packages/$pkg"
    dart pub get
    dart test -j 2
    cd - > /dev/null
done
```

Sources: [pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L1-L5), [pubspec.yaml](packages/zuraffa_ocr_platform/pubspec.yaml#L1-L5), [pubspec.yaml](packages/zuraffa_ocr_android/pubspec.yaml#L1-L5), [pubspec.yaml](packages/zuraffa_ocr_ios/pubspec.yaml#L1-L5), [pubspec.yaml](packages/zuraffa_ocr_macos/pubspec.yaml#L1-L5)

## Test Patterns That Keep the Suite Offline

Every test file in the repository uses one or more of four composable patterns. Understanding these patterns is the key to reading any test in the suite and to writing new ones.

### Pattern 1 — The Recording Port

The `_RecordingPort` class in `ocr_service_test.dart` implements `OcrPort` and appends a string to a `calls` list on every method invocation. This lets tests assert both **return values** and **call ordering** without any native runtime. The service facade is tested against this port exactly as it would be tested against a real adapter.

```dart
class _RecordingPort implements OcrPort {
  final List<String> calls = [];

  @override
  Future<bool> isSupported() async {
    calls.add('isSupported');
    return true;
  }
  // ... compile, invoke, unload similarly record and return canned data
}
```

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L8-L40)

### Pattern 2 — The Fake Channel Closure

Each adapter test constructs a real adapter channel (e.g., `AndroidOcrChannel`) with an inline `invoke` closure. The closure receives `(method, args)` and returns a `Map<String, Object?>`. The channel feeds this closure into `PlatformOcrEnvelope`, which decodes the result, maps errors, and enforces timeouts — all using production code.

```dart
final channel = AndroidOcrChannel(
  invoke: (_, __) async => {'supported': true},
);
final port = AndroidOcrPort(channel: channel);

expect(await port.isSupported(), isTrue);
```

Sources: [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L12-L19)

### Pattern 3 — The Timeout via Completer

To test the envelope's timeout path without waiting 30 seconds, tests inject a `Completer` that never completes and set a short timeout (20 ms). The envelope's `Future.timeout` fires, the `_EnvelopeTimeout` sentinel is caught, and the adapter's typed `timeout` exception is thrown.

```dart
final channel = AndroidOcrChannel(
  invoke: (_, __) => Completer<Map<String, Object?>>().future,
  timeout: const Duration(milliseconds: 20),
);

await expectLater(
  channel.call('isSupported', const {}),
  throwsA(
    isA<AndroidOcrException>()
        .having((e) => e.code, 'code', 'timeout'),
  ),
);
```

Sources: [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L55-L68), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L59-L69)

### Pattern 4 — The Unwired Registration Guard

Tests verify that registering dependencies **without** a port or channel produces typed failures rather than null dereferences. The `_UnwiredOcrPort` placeholder in the core package and the `channel_not_wired` closure in each adapter's `register` function ensure that every operation surfaces a typed exception with a specific code.

```dart
final getIt = GetIt.instance;
await getIt.reset();
registerAndroidOcrDependencies(getIt);  // no channel passed

final port = getIt<OcrPort>();
await expectLater(
  port.isSupported(),
  throwsA(
    isA<AndroidOcrException>()
        .having((e) => e.code, 'code', 'channel_not_wired'),
  ),
);
```

Sources: [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L70-L84), [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L17-L25), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L69-L99)

## Reading Test Output: Failure Codes at a Glance

When a test fails, the output names the **typed failure code** that was thrown (or expected but not thrown). The table below maps each code to its meaning and the layer that produces it, so you can diagnose failures without reading the full source.

| Failure Code | Layer | Recoverable | Meaning |
|---|---|---|---|
| `not_compiled` | `OcrService` | `false` | `call()` or `unload()` invoked before `compile()` |
| `already_compiled` | `OcrService` | `false` | `compile()` called with an `id` already in the registry |
| `port_not_wired` | `OcrService` (`_UnwiredOcrPort`) | `false` | No `OcrPort` registered; service resolved over placeholder |
| `channel_not_wired` | Adapter `register` function | `false` | No channel injected; every call throws this code |
| `timeout` | `PlatformOcrEnvelope` | `true` | Platform call exceeded the timeout window |
| `malformed_response` | `PlatformOcrEnvelope` | `false` | Platform returned a non-map payload |
| `malformed_value` | `OcrValue.decode` | `false` | Payload cannot be decoded into any `OcrValue` subtype |
| `channel_error` | `PlatformOcrEnvelope` | `false` | Transport threw an unrecognized exception |

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L28-L34), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L55-L62), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L72-L77), [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L18-L25), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L64-L85), [ocr_value.dart](packages/zuraffa_ocr/lib/src/ocr_value.dart#L29-L34)

## Troubleshooting

| Symptom | Likely Cause | Resolution |
|---|---|---|
| `dart pub get` fails with network error | No cached packages; offline machine without prior resolution | Run once on a connected machine, then copy `.dart_tool/` and `pubspec.lock` |
| Tests hang indefinitely | Concurrency flag omitted; default fan-out starves the host | Always pass `-j 2` |
| `port_not_wired` in a test that expects success | `registerOcrDependencies` called without `port:` and no adapter registered first | Wire the adapter's `register…Dependencies` before resolving `OcrService` |
| `channel_not_wired` in an adapter test | `register…OcrDependencies(getIt)` called without `channel:` | Pass a `…OcrChannel(invoke: …)` to the register call |
| Timeout test takes 30 s instead of 20 ms | Custom `timeout:` not forwarded to the channel | Pass `timeout:` to the channel constructor or to `register…Dependencies` |

Sources: [AGENTS.md](AGENTS.md#L153-L173), [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L12-L16), [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L21-L24)

## Where to Go Next

Now that you can run the suite offline, the following pages deepen your understanding of the contracts the tests verify:

- **[Test Harnesses: Recording Ports, Fake Channels, and Envelope Contracts](23-test-harnesses-recording-ports-fake-channels-and-envelope-contracts)** — a deeper tour of every test pattern in the suite, including the envelope contract tests and the adapter-specific taxonomy tests.
- **[Failure-Code Reference: port_not_wired, channel_not_wired, timeout, malformed_response](24-failure-code-reference-port_not_wired-channel_not_wired-timeout-malformed_response)** — an exhaustive reference for every typed failure code, its producer, and its recoverable flag.
- **[The Ocr Port Contract and the Compile-Invoke-Unload Lifecycle](6-the-ocr-port-contract-and-the-compile-invoke-unload-lifecycle)** — the production contract that the `OcrService` tests exercise.
- **[The Shared Channel Envelope: Timeouts, Payload Validation, and Error Mapping](10-the-shared-channel-envelope-timeouts-payload-validation-and-error-mapping)** — the production code behind the envelope contract tests.