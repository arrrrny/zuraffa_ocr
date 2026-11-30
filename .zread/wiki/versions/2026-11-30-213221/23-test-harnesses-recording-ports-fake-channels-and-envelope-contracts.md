The `zuraffa_ocr` suite runs entirely offline because every test replaces exactly one boundary with a hand-written double. There are no emulators, no `TestDefaultBinaryMessenger` wiring, and no native WASM engines in the loop — instead each package's tests target the seam it owns: a **recording port** for the core service, a **fake channel** for each platform adapter, and a set of **envelope contracts** for the shared transport machinery. This page documents those three harness patterns, the deterministic techniques that make them reliable (never-completing futures for timeouts, `GetIt` resets for DI isolation), and the template-driven mirroring that keeps the Android, iOS, and macOS harnesses structurally identical.

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L1-L50), [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L1-L27), [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L1-L10)

## The Three-Tier Harness Architecture

The harness layout is a mirror of the production layering: each test file doubles the boundary that its package is responsible for, and nothing more. The core package fakes the **port**, the platform package fakes the **transport invoke**, and each adapter package fakes the **channel** while exercising the real port and exception types. This one-seam-per-tier discipline is what lets the whole suite run with a single `dart test` invocation and no platform runtime.

```mermaid
graph TD
    subgraph CORE["zuraffa_ocr (core)"]
        RP["_RecordingPort<br/>implements OcrPort"]
        OS["OcrService<br/>(real)"]
        RP -->|"records every call"| OS
    end
    subgraph PLAT["zuraffa_ocr_platform"]
        ENV["PlatformOcrEnvelope<br/>(real)"]
        ST["_Typed / _EnvelopeFailure<br/>+ typedFactory"]
        ST -->|"onTyped / mapNativeError"| ENV
    end
    subgraph ADAPT["zuraffa_ocr_android · _ios · _macos"]
        FC["Fake Channel<br/>invoke closure"]
        PORT["AndroidOcrPort<br/>(real)"]
        EXC["AndroidOcrException<br/>(real)"]
        FC -->|"ChannelInvoke seam"| PORT
        PORT -->|"throws"| EXC
    end
```

The table below summarizes which component each harness file doubles versus exercises for real, which is the fastest way to reason about what a given test is actually proving.

| Harness file | Doubled (test) | Exercised (real) | Primary assertions |
|---|---|---|---|
| `ocr_service_test.dart` | `OcrPort` via `_RecordingPort` | `OcrService`, `registerOcrDependencies`, `OcrValue` | Routing, lifecycle guards, DI fallback |
| `ocr_value_test.dart` | nothing | `OcrValue` codec | Encode/decode round-trip |
| `platform_ocr_envelope_test.dart` | `ChannelInvoke` + exception types | `PlatformOcrEnvelope` | Six envelope code paths |
| `android/ios/macos_ocr_adapter_test.dart` | `ChannelInvoke` closure | Port, channel, exception, registration | Success, taxonomy, timeout, unwired |

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L8-L50), [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L7-L27), [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L12-L16)

## Recording Ports: Faking the OcrPort Contract

The core package's central test double is `_RecordingPort`, a hand-written `implements OcrPort` that does two jobs at once: it returns canned values so the service can be exercised end-to-end, and it appends a string tag to a public `calls` list so tests can assert **routing** independently of **results**. The `compile` method records `compile:$id`, `invoke` records `invoke:$id:$export`, and `unload` records `unload:$id`, giving each lifecycle transition a greppable signature.

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L8-L40), [ocr_port.dart](packages/zuraffa_ocr/lib/src/ocr_port.dart#L9-L30)

Because the port is a real Dart object with no channel behind it, the service tests verify the facade's own responsibilities without any transport. The canonical example compiles a module, then calls it, and asserts both that the module registered (`service.compiledModules, contains('demo')`) and that the call routed through the port (`port.calls, contains('invoke:demo:run')`) — two orthogonal facts that a mock returning a fixed value could not separate.

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L52-L71), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L24-L47)

The recording port also underpins the lifecycle-guard tests, which never touch a channel at all. Calling before compiling surfaces the typed `not_compiled` failure, a double compile surfaces `already_compiled`, and unloading removes the module so subsequent calls fail typed — all asserted against `OcrException.code` and `.recoverable` rather than message text.

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L73-L107), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L28-L63)

The final pair of service tests exercises the dependency-injection seam by resetting the global locator and registering with and without a port. Without a port, the service resolves over the `_UnwiredOcrPort` placeholder and surfaces `port_not_wired`; with a `_RecordingPort` supplied, `supported()` returns `true`. This proves the fallback wiring in `registerOcrDependencies` without any platform code.

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L109-L131), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L69-L120)

## Fake Channels: Injecting the Transport Seam

Each adapter package exposes its transport as an injectable `ChannelInvoke` closure — `FutureOr<Object?> Function(String method, Map<String, Object?> args)` — rather than constructing a `MethodChannel` internally. The harness exploits this directly: a fake channel is just an inline closure passed to the channel constructor, so no binary-messenger setup is required and the test never leaves the Dart VM.

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L5-L8), [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L18-L24)

The closure signature `(_, __)` is the idiomatic way to ignore the `method` and `args` parameters when a test only cares about the returned payload, while `(method, args)` captures them when the test needs to assert on the call shape. The success test injects `{'supported': true}` and asserts the port decodes it to `true`; the invoke test injects `{'values': [42]}` and asserts the port decodes the raw int back into an `OcrI32`.

Sources: [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L12-L36), [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L15-L57)

The fake channel also drives the taxonomy and unwired tests. Injecting an `{'error': {'code': 'not_supported', ...}}` payload exercises the real `AndroidOcrChannel` → `PlatformOcrEnvelope` → `AndroidOcrException` chain, asserting the mapped `code` and `recoverable` flag. The unwired test instead resets `GetIt` and registers with no channel, proving the registration seam substitutes a `channel_not_wired`-throwing channel rather than a null dereference.

Sources: [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L38-L84), [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L12-L35), [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L38-L43)

## Envelope Contracts: Testing the Shared Machinery in Isolation

The platform package tests `PlatformOcrEnvelope` directly, and deliberately avoids depending on any concrete adapter. It defines local stand-in exception types (`_Typed`, `_EnvelopeFailure`) and a `typedFactory` closure, then injects them as the envelope's `onTyped` and `mapNativeError` hooks. This proves the envelope is **adapter-agnostic**: it never invents an exception type of its own, it only builds failures through the factory it was handed.

Sources: [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L7-L27), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L10-L25)

The six envelope tests map one-to-one onto the six branches of `PlatformOcrEnvelope.call`, which is why the harness reads as a contract specification rather than a collection of examples. Each test injects a different `invoke` behavior and asserts the exact typed outcome.

| Test | Injected `invoke` behavior | Expected outcome | Envelope branch |
|---|---|---|---|
| decodes success payloads | returns `{'supported': true}` | returns the map | success return |
| native error payloads | returns `{'error': {...}}` + `mapNativeError` | mapped `_Typed` | `_typedError` mapped |
| unmapped native codes | returns `{'error': {'code':'weird'}}`, no mapper | `_EnvelopeFailure('weird', recoverable:false)` | `_typedError` fallthrough |
| past-timeout call | never-completing `Completer` + 20 ms timeout | `timeout`, `recoverable:true` | `on _EnvelopeTimeout` |
| non-map payloads | returns `[1, 2, 3]` | `malformed_response` | non-map guard |
| adapter-typed failures | throws `_Typed` + `isTypedError` predicate | `_Typed` passes through | `catch` rethrow |

Sources: [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L30-L121), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L54-L102)

The unmapped-code test is the subtle one: when `mapNativeError` is absent (or returns null), the envelope falls back to `onTyped(code, message, recoverable: false)`, preserving the native code verbatim as a non-recoverable failure. The typed-passthrough test covers the complementary case — a typed exception thrown *inside* the transport is recognized by the `isTypedError` predicate and rethrown without double-wrapping.

Sources: [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L57-L74), [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L109-L121), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L70-L77)

## Deterministic Techniques: Timeouts and DI Isolation

Two small techniques make the harnesses deterministic without real waiting or global-state leakage. The **timeout technique** injects a `Completer<Map<String, Object?>>().future` — a future that never completes — paired with a short `timeout: Duration(milliseconds: 20)`. The envelope's internal `.timeout()` fires, throws its private `_EnvelopeTimeout` sentinel, and the envelope converts that into the adapter's typed recoverable `timeout`. Because the completer never completes, the test is not racing a real async operation; it is deterministically exercising the timeout branch.

Sources: [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L76-L92), [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L55-L68), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L27-L32)

The **DI isolation technique** is `await getIt.reset()` at the top of every registration test. Because `GetIt.instance` is a global singleton, tests that register ports or channels must clear it first to avoid cross-test bleed. This appears in both the core `port_not_wired` test and each adapter's `channel_not_wired` test, and it is what allows the suite to assert the "nothing wired" fallback path safely and repeatedly.

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L109-L123), [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L70-L84)

## Mirrored Harnesses Across Platforms

The three adapter harnesses are structural clones generated from a single template — the header comment `Generated by zfa package create-plugin` marks them as scaffold output. The iOS and macOS files are byte-for-byte identical to the Android file modulo the platform identifier: `AndroidOcrChannel` → `IosOcrChannel` → `MacosOcrChannel`, `AndroidOcrException` → `IosOcrException`, and `registerAndroidOcrDependencies` → `registerIosOcrDependencies` / `registerMacosOcrDependencies`. The same five-test spine — success, invoke decode, taxonomy, timeout, unwired — runs against each platform.

Sources: [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L1-L10), [ios_ocr_adapter_test.dart](packages/zuraffa_ocr_ios/test/ios_ocr_adapter_test.dart#L1-L16), [macos_ocr_adapter_test.dart](packages/zuraffa_ocr_macos/test/macos_ocr_adapter_test.dart#L1-L16)

This mirroring is not accidental duplication; it is enforced by the shared `PlatformOcrEnvelope` and the identical channel shape. Each platform's channel is the same envelope with a different `recoverableCodes` data set and exception type, so the same harness body legitimately verifies all three. When a new platform is added, the harness is copied and the identifiers renamed — the test contract stays fixed.

Sources: [ios_ocr_channel.dart](packages/zuraffa_ocr_ios/lib/src/ios_ocr_channel.dart#L8-L44), [macos_ocr_channel.dart](packages/zuraffa_ocr_macos/lib/src/register.dart#L12-L35), [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L8-L44)

## Running and Reading the Harnesses

To run the full offline suite, execute `dart test` from each package directory (or the repository's test script); every harness above runs with no platform dependencies. When reading a failure, first identify which tier the test belongs to — a core failure points at the service or codec, an envelope failure points at the shared transport branches, and an adapter failure points at the channel wiring or taxonomy — then use the contract matrix above to map the asserted `code` to the exact envelope branch that produced it.

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L42-L50), [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L29-L30), [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L10-L11)

For the full catalog of failure codes these harnesses assert against (`port_not_wired`, `channel_not_wired`, `timeout`, `malformed_response`, and the lifecycle codes), continue to [Failure-Code Reference: port_not_wired, channel_not_wired, timeout, malformed_response](24-failure-code-reference-port_not_wired-channel_not_wired-timeout-malformed_response). To understand the production contracts these doubles stand in for, read [The Ocr Port Contract and the Compile-Invoke-Unload Lifecycle](6-the-ocr-port-contract-and-the-compile-invoke-unload-lifecycle) and [The Shared Channel Envelope: Timeouts, Payload Validation, and Error Mapping](10-the-shared-channel-envelope-timeouts-payload-validation-and-error-mapping). For how these tests fit the red-green-refactor loop, see [Red-Green-Refactor Loop and Verification Evidence](15-red-green-refactor-loop-and-verification-evidence).