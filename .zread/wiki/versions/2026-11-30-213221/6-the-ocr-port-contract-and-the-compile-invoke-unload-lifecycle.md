This page dissects the **pure-Dart seam** that every OCR platform adapter must implement — the `OcrPort` — and the **three-phase lifecycle** (`compile` → `invoke` → `unload`) that governs how a WebAssembly module moves from raw bytes to a bound, callable, and finally released resource. It is the conceptual keystone for the platform transport layer: once you understand the contract and its state machine, the channel envelope, the value encoding, and the adapter anatomy all fall into place as downstream consequences. The focus here is deliberately narrow — the *contract* and the *lifecycle* — while the facade internals, value encoding, and failure taxonomy are treated in their own pages.

Sources: [zuraffa_ocr.dart](packages/zuraffa_ocr/lib/zuraffa_ocr.dart#L1-L14), [ocr_port.dart](packages/zuraffa_ocr/lib/src/ocr_port.dart#L1-L31)

## The Port Contract: A Pure-Dart Seam

The `OcrPort` is an `abstract class` with exactly four operations, and its defining architectural property is that it is **transport-agnostic**. The class carries no channel, no `MethodChannel`, no platform import — only `dart:typed_data` and the core value/module types. The doc comment states the intent explicitly: *"Pure Dart — the transport is injected behind the platform envelope, so tests run offline with fake channels."* This is the seam that makes the entire suite runnable without a device: an adapter supplies the transport, a test supplies a recording fake, and the contract between them never changes.

| Operation | Signature | Role in the lifecycle |
|-----------|-----------|-----------------------|
| `isSupported()` | `Future<bool>` | Capability probe — can the host run WebAssembly at all |
| `compile` | `Future<OcrModule> compile({required String id, required Uint8List bytes})` | **Phase 1** — compile bytes and bind the result to `id` |
| `invoke` | `Future<List<OcrValue>> invoke({required String id, required String export, List<OcrValue> args})` | **Phase 2** — call an exported function on a compiled module |
| `unload` | `Future<void> unload({required String id})` | **Phase 3** — release the compiled module |

The contract is intentionally minimal: `id` is the *only* handle that threads through `compile`, `invoke`, and `unload`, and `export` names the WebAssembly export to call. Everything else — how bytes travel, how values encode, how errors surface — is pushed outward to the transport and the value layer, keeping the port itself a stable, platform-neutral target.

Sources: [ocr_port.dart](packages/zuraffa_ocr/lib/src/ocr_port.dart#L1-L31)

## The Compile-Invoke-Unload State Machine

The lifecycle is a strict three-state machine keyed on the module `id`. A module does not exist until `compile` binds it; `invoke` is only legal while it is bound; `unload` is the sole transition that releases it. The diagram below shows the legal transitions and the terminal states — every arrow is a method on the port, and every "illegal" path is converted into a typed failure before it ever reaches the platform.

```mermaid
stateDiagram-v2
    [*] --> Absent
    Absent --> Compiled: compile(id, bytes)
    Compiled --> Compiled: invoke(id, export, args)
    Compiled --> Absent: unload(id)
    Absent --> Absent: invoke / unload (rejected)
    Compiled --> Compiled: compile (rejected)
```

The state is held in the `OcrService` facade's private registry, `Map<String, OcrModule> _modules`, and exposed read-only through `compiledModules`. The facade enforces the transitions with two guards: `_requireCompiled(id)` throws a non-recoverable `not_compiled` when `invoke` or `unload` targets an id that was never compiled (or was already unloaded), and the `compile` path throws `already_compiled` when the id is already present. Both guards fire **before** the port is touched, so a lifecycle mistake never becomes a platform round-trip.

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L10-L63)

## OcrModule: The Lifecycle Handle

The `OcrModule` is the value object that `compile` returns and that the registry stores. It is deliberately tiny — a `const` class with just `id` and `byteLength` — and its doc comment frames its entire reason for existing: *"A compiled WebAssembly module, bound to [id] inside the owning engine/adapter until unloaded."* The `byteLength` field is the one piece of runtime feedback the contract surfaces to the caller, and the Android adapter shows how it is populated defensively: it prefers the native `byteLength` from the response map and falls back to `bytes.lengthInBytes` when the platform omits it. The module handle is thus both an identity token and a lightweight receipt of what was compiled.

Sources: [ocr_module.dart](packages/zuraffa_ocr/lib/src/ocr_module.dart#L1-L9), [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L21-L35)

## How an Adapter Realizes the Port

An adapter satisfies the contract by implementing `OcrPort` and delegating each method to a channel call. The Android adapter is the canonical shape: `AndroidOcrPort` holds an `AndroidOcrChannel` and translates each port operation into a named method call (`isSupported`, `compile`, `invoke`, `unload`) with a typed argument map. The channel itself is a thin wrapper over the shared `PlatformOcrEnvelope`, so the port's four methods map one-to-one onto envelope calls — the contract is preserved verbatim across the boundary.

```mermaid
sequenceDiagram
    participant Caller
    participant Service as OcrService
    participant Port as AndroidOcrPort
    participant Channel as AndroidOcrChannel
    participant Envelope as PlatformOcrEnvelope
    Caller->>Service: compile(id, bytes)
    Service->>Port: compile(id, bytes)
    Port->>Channel: call('compile', {id, bytes})
    Channel->>Envelope: call(method, args)
    Envelope-->>Caller: OcrModule (or typed failure)
```

The `invoke` path additionally shows the encode/decode contract in action: outgoing `OcrValue` args are encoded via `arg.encode()` into the argument list, and the returned `values` list is decoded element-by-element with `OcrValue.decode`. A missing value list is rejected as a non-recoverable `malformed_response` — a failure raised at the adapter edge, not the core. The full anatomy of this channel/port/exception/registration seam is the subject of [Adapter Anatomy: Channel, Port, Exception, and Registration Seams](11-adapter-anatomy-channel-port-exception-and-registration-seams).

Sources: [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L1-L63), [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L1-L44), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L34-L92)

## Lifecycle Guarantees and Where They Live

The contract's guarantees are distributed across three layers, and knowing which layer owns which guarantee is the key to reasoning about failures. The table below maps each guarantee to its enforcement point and the page that covers it in depth — this page owns only the *contract and state machine* column.

| Guarantee | Enforced by | Failure code | Deep-dive page |
|-----------|-------------|--------------|----------------|
| No call before compile / after unload | `OcrService._requireCompiled` | `not_compiled` | [Ocr Service Facade](7-ocr-service-facade-module-registry-lifecycle-guards-and-di-registration) |
| No double compile of the same id | `OcrService.compile` | `already_compiled` | [Ocr Service Facade](7-ocr-service-facade-module-registry-lifecycle-guards-and-di-registration) |
| No null-deref when no adapter wired | `_UnwiredOcrPort` placeholder | `port_not_wired` | [Ocr Service Facade](7-ocr-service-facade-module-registry-lifecycle-guards-and-di-registration) |
| Transport present when adapter wired | `registerAndroidOcrDependencies` fallback | `channel_not_wired` | [Adapter Anatomy](11-adapter-anatomy-channel-port-exception-and-registration-seams) |
| Call bounded in time | `PlatformOcrEnvelope` timeout | `timeout` (recoverable) | [The Shared Channel Envelope](10-the-shared-channel-envelope-timeouts-payload-validation-and-error-mapping) |
| Payload well-formed | Envelope + adapter `values` check | `malformed_response` | [The Shared Channel Envelope](10-the-shared-channel-envelope-timeouts-payload-validation-and-error-mapping) |

The `_UnwiredOcrPort` deserves special mention because it is the contract's own safety net: when no adapter is registered, `registerOcrDependencies` binds the service to a placeholder whose every method throws a non-recoverable `port_not_wired`. This means the lifecycle is *always* well-defined — even an unwired system fails typed, never with a null dereference at resolve time.

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L55-L120), [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L8-L35)

## Verifying the Lifecycle Offline

The lifecycle is verified without any platform by a `_RecordingPort` test double that implements `OcrPort` and records each call as a string (`compile:demo`, `invoke:demo:run`, `unload:demo`). The test suite walks the full state machine: a successful compile-then-call, a `not_compiled` rejection on call-before-compile, an `already_compiled` rejection on double compile, and a post-unload call that fails typed. Because the port is pure Dart, these tests run in milliseconds with `dart test` and no device — the direct payoff of the transport-injection design. The recording-port harness pattern is detailed in [Test Harnesses: Recording Ports, Fake Channels, and Envelope Contracts](23-test-harnesses-recording-ports-fake-channels-and-envelope-contracts).

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L8-L107)

## Where to Go Next

With the contract and lifecycle established, the natural progression is to see how the facade that enforces it is built, then how values survive the crossing, then how failures are classified:

1. [Ocr Service Facade: Module Registry, Lifecycle Guards, and DI Registration](7-ocr-service-facade-module-registry-lifecycle-guards-and-di-registration) — the registry and guards in full.
2. [Value Encoding Across the Channel Boundary (i32/i64/f32/f64)](8-value-encoding-across-the-channel-boundary-i32-i64-f32-f64) — how `OcrValue.encode`/`decode` carry scalars losslessly.
3. [Typed Failure Taxonomy and the Recoverable Flag](9-typed-failure-taxonomy-and-the-recoverable-flag) — the meaning of `code` + `recoverable`.
4. [Adapter Anatomy: Channel, Port, Exception, and Registration Seams](11-adapter-anatomy-channel-port-exception-and-registration-seams) — the full adapter shape this page only sketched.