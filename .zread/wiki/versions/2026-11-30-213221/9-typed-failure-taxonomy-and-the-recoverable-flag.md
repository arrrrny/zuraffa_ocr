Every operation in the `zuraffa_ocr` stack — value decoding, module lifecycle, platform transport, and dependency wiring — fails through a **single, uniform shape**: a typed exception carrying a machine-readable `code`, a human-readable `message`, and a boolean `recoverable` flag. This page documents the *taxonomy* (the families of typed failures and the seam that unifies them) and the *semantics of the recoverable flag* (what it means, how it is assigned, and how callers should act on it). It deliberately stops short of the exhaustive per-code catalog, which lives in [Failure-Code Reference: port_not_wired, channel_not_wired, timeout, malformed_response](24-failure-code-reference-port_not_wired-channel_not_wired-timeout-malformed_response), and short of the envelope internals covered in [The Shared Channel Envelope: Timeouts, Payload Validation, and Error Mapping](10-the-shared-channel-envelope-timeouts-payload-validation-and-error-mapping).

Sources: [ocr_exception.dart](packages/zuraffa_ocr/lib/src/ocr_exception.dart#L1-L17), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L34-L52)

## One Shape, Two Families

The taxonomy is built on a deliberate duplication: the core package defines `OcrException`, and each platform adapter defines its own structurally identical exception (`AndroidOcrException`, `IosOcrException`, `MacosOcrException`). All four carry the same three fields — `String code`, `String message`, and a **required** `bool recoverable` — and all four expose a `toString()` that surfaces the code and the flag together. The duplication is not accidental; it is what lets each adapter own its failure type while the shared envelope machinery stays free of any core dependency. The core type is the one the service facade and value codec raise, while the adapter types are the ones the platform layer raises on the adapter's behalf.

Sources: [ocr_exception.dart](packages/zuraffa_ocr/lib/src/ocr_exception.dart#L2-L15), [android_ocr_exception.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_exception.dart#L1-L16), [ios_ocr_exception.dart](packages/zuraffa_ocr_ios/lib/src/ios_ocr_exception.dart#L1-L16), [macos_ocr_exception.dart](packages/zuraffa_ocr_macos/lib/src/macos_ocr_exception.dart#L1-L16)

| Family | Defined in | Raised by | Example codes |
|--------|-----------|-----------|---------------|
| Core | `zuraffa_ocr` (`OcrException`) | `OcrService`, `OcrValue.decode`, unwired port placeholder | `not_compiled`, `already_compiled`, `port_not_wired`, `malformed_value` |
| Adapter | `zuraffa_ocr_android` / `_ios` / `_macos` | Envelope `call`, adapter `invoke`, unwired-channel registration | `timeout`, `channel_error`, `malformed_response`, `channel_not_wired`, native codes |

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L24-L77), [ocr_value.dart](packages/zuraffa_ocr/lib/src/ocr_value.dart#L29-L33), [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L48-L55)

The relationship between the two families and the seam that bridges them is shown below. The envelope holds no reference to either concrete type; it holds three function-typed seams (`onTyped`, `mapNativeError`, `isTypedError`) that the adapter fills with its own type.

```mermaid
classDiagram
    class OcrException {
        +String code
        +String message
        +bool recoverable
    }
    class AndroidOcrException {
        +String code
        +String message
        +bool recoverable
    }
    class IosOcrException {
        +String code
        +String message
        +bool recoverable
    }
    class MacosOcrException {
        +String code
        +String message
        +bool recoverable
    }
    class PlatformOcrEnvelope {
        +ChannelInvoke invoke
        +PlatformExceptionFactory onTyped
        +PlatformErrorMapper mapNativeError
        +TypedErrorPredicate isTypedError
        +call(method, args)
    }
    PlatformOcrEnvelope ..> AndroidOcrException : builds via onTyped
    PlatformOcrEnvelope ..> IosOcrException : builds via onTyped
    PlatformOcrEnvelope ..> MacosOcrException : builds via onTyped
    OcrException <|.. AndroidOcrException : same shape
    OcrException <|.. IosOcrException : same shape
    OcrException <|.. MacosOcrException : same shape
```

Sources: [ocr_exception.dart](packages/zuraffa_ocr/lib/src/ocr_exception.dart#L2-L11), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L10-L25)

## The Factory Seam That Unifies the Families

The load-bearing design decision is that **the shared envelope never invents an exception type of its own**. Instead it declares three typedefs — `PlatformExceptionFactory` (builds the adapter's typed failure from a code, message, and required `recoverable`), `PlatformErrorMapper` (maps a native code to a typed failure, or returns `null` to fall through), and `TypedErrorPredicate` (recognizes the adapter's own type so it is not double-wrapped). The adapter's channel wires these three seams to its concrete type, which is why the same envelope code produces `AndroidOcrException` on Android and `IosOcrException` on iOS without a single conditional. The doc comment on the factory states the rule plainly: *"the core never invents an exception type of its own."*

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L10-L25), [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L30-L36)

When a native call returns an error *payload* (a map under the `'error'` key rather than a thrown transport failure), the envelope routes it through `_typedError`, which first offers the code to the adapter's `mapNativeError` hook and, only if that returns `null`, falls back to the adapter's `onTyped` factory with `recoverable: false`. An absent code defaults to the literal `'unknown'`, and an absent message defaults to the empty string, so a malformed native error can never crash the mapper itself.

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L86-L102)

## Where Failures Originate: Four Layers

Failures enter the taxonomy from four distinct layers, and each layer owns a disjoint set of codes. The value layer rejects undecodable scalars, the service layer guards the compile/invoke/unload lifecycle, the envelope layer classifies transport outcomes, and the adapter layer guards its own registration and response shape. The diagram below traces a single `invoke` from caller to native and back, marking where each typed failure can be raised; the table that follows enumerates the codes per layer with their recoverable assignment.

```mermaid
flowchart TD
    Caller["Caller: service.call(...)"] --> Service{"OcrService lifecycle guard"}
    Service -->|"id not compiled"| NotCompiled["not_compiled (recoverable: false)"]
    Service --> Port["Adapter OcrPort.invoke"]
    Port --> Encode["args.map(encode)"]
    Encode --> ValueDecode{"OcrValue.decode per element"}
    ValueDecode -->|"undecodable element"| MalformedValue["malformed_value (recoverable: false)"]
    Port --> Envelope["PlatformOcrEnvelope.call"]
    Envelope -->|"past timeout"| Timeout["timeout (recoverable: true)"]
    Envelope -->|"thrown transport failure"| ChannelError["channel_error (recoverable: false)"]
    Envelope -->|"non-map payload"| MalformedResponse["malformed_response (recoverable: false)"]
    Envelope -->|"error payload"| NativeMap["mapNativeError or onTyped fallback"]
    Port -->|"values not a List"| MalformedResponse2["malformed_response (recoverable: false)"]
```

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L40-L63), [ocr_value.dart](packages/zuraffa_ocr/lib/src/ocr_value.dart#L20-L34), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L54-L92), [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L37-L57)

| Layer | Owner | Codes raised | Recoverable |
|-------|-------|--------------|-------------|
| Value decode | `OcrValue.decode` | `malformed_value` | `false` |
| Service lifecycle | `OcrService` | `not_compiled`, `already_compiled` | `false` |
| Service wiring | `_UnwiredOcrPort` | `port_not_wired` | `false` |
| Envelope transport | `PlatformOcrEnvelope.call` | `timeout`, `channel_error`, `malformed_response`, unmapped native codes | `true` (timeout only), otherwise `false` |
| Adapter registration | `register*OcrDependencies` | `channel_not_wired` | `false` |
| Adapter response | Adapter `invoke` | `malformed_response` | `false` |

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L24-L98), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L64-L102), [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L17-L25), [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L48-L55)

## The Recoverable Flag: Retryable vs Terminal

The `recoverable` flag is the taxonomy's **actionability signal**: it tells a caller whether the failure is a transient condition that a later attempt could plausibly resolve, or a terminal condition that retrying will only reproduce. The rule the codebase follows is consistent and can be stated as a single decision: **`recoverable: true` is reserved for conditions outside the caller's control that may change over time; `recoverable: false` marks everything the caller must fix — a wiring mistake, a lifecycle violation, or a corrupt payload.** Timeout is the canonical `true` case because the platform was merely slow; `port_not_wired` and `channel_not_wired` are the canonical `false` cases because no amount of retrying registers a missing dependency.

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L64-L69), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L72-L77)

| Recoverable | Meaning | Representative codes | Caller action |
|-------------|---------|----------------------|---------------|
| `true` | Transient; may succeed on retry | `timeout`, native `user_cancelled`, `api_unavailable`, `not_supported` | Back off and retry, or surface as a soft error |
| `false` | Terminal; retrying reproduces it | `port_not_wired`, `channel_not_wired`, `not_compiled`, `already_compiled`, `malformed_response`, `malformed_value`, `channel_error`, unmapped native codes | Fix wiring/lifecycle/payload; do not blind-retry |

Sources: [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L9-L16), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L70-L85), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L28-L34)

## How Each Origin Assigns Recoverable

Recoverability is assigned by three different mechanisms depending on the origin, and understanding which mechanism is in play explains why a given code carries the flag it does. Native error codes are classified **data-driven** through a per-adapter `recoverableCodes` set; envelope-internal conditions are **hard-coded** at the throw site; and core lifecycle/wiring/value conditions are **hard-coded constants** in the core package. The native set is the only one an adapter author edits, and its contract is explicit: listed codes map to `recoverable: true`, and *everything else — including unknown codes — is non-recoverable and preserved verbatim.*

Sources: [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L9-L16), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L38-L43)

| Assignment mechanism | Where | Codes | Recoverable rule |
|----------------------|-------|-------|------------------|
| Data-driven set | Adapter `recoverableCodes` + `_mapNativeError` | `user_cancelled`, `api_unavailable`, `not_supported`, `timeout` | `true` if in set, else `false` (verbatim) |
| Hard-coded at throw | Envelope `call` | `timeout`, `channel_error`, `malformed_response` | `true` / `false` / `false` |
| Hard-coded constant | Core service, value, unwired port | `not_compiled`, `already_compiled`, `port_not_wired`, `malformed_value` | always `false` |
| Hard-coded constant | Adapter registration, adapter `invoke` | `channel_not_wired`, `malformed_response` | always `false` |

Sources: [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L11-L43), [ios_ocr_channel.dart](packages/zuraffa_ocr_ios/lib/src/ios_ocr_channel.dart#L11-L43), [macos_ocr_channel.dart](packages/zuraffa_ocr_macos/lib/src/macos_ocr_channel.dart#L11-L43), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L55-L77)

## No Double Wrapping: The Pass-Through Rule

A typed failure that originates *inside* the injected transport must survive the envelope unchanged, or the taxonomy would fragment into nested wrappers that callers cannot match on. The envelope enforces this with the `isTypedError` predicate: in its `catch` block it rethrows any error the predicate recognizes, and only wraps unrecognized failures as `channel_error`. A companion sentinel, the private `_EnvelopeTimeout`, is thrown by the `onTimeout` callback and is caught one frame up to become the typed `timeout` — the doc comment guarantees it is *"never observable outside `call`."* Together these two mechanisms mean a typed failure always reaches the caller as exactly one typed failure, never a wrapper around a wrapper.

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L27-L32), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L59-L77)

## Verification Evidence

The taxonomy and the flag are pinned by offline tests at every layer, which is possible precisely because no platform is required — the envelope and the core are pure Dart. The envelope suite asserts the recoverable assignment for `timeout` (`true`), unmapped native codes (`false`), and the pass-through of an already-typed failure; the service suite asserts `not_compiled` and `port_not_wired` are non-recoverable; and the adapter suite asserts a native `not_supported` maps to `recoverable: true` while `channel_not_wired` is non-recoverable.

Sources: [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L57-L121), [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L73-L123), [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L38-L84)

| Test suite | Assertion | Recoverable verified |
|------------|-----------|----------------------|
| Envelope | Unmapped native code falls through to factory | `false` |
| Envelope | Past-timeout call surfaces typed `timeout` | `true` |
| Envelope | Adapter-typed failure passes through unwrapped | (identity preserved) |
| Service | Call before compile surfaces `not_compiled` | `false` |
| Service | Registration without a port surfaces `port_not_wired` | (code asserted) |
| Adapter | Native `not_supported` maps through taxonomy | `true` |
| Adapter | Unwired registration surfaces `channel_not_wired` | (code asserted) |

Sources: [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L57-L121), [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L73-L123), [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L38-L84)

## Where to Go Next

With the taxonomy's shape and the recoverable flag established, the natural progression is to descend into the layer that produces most transport failures, then to the adapter that hosts the taxonomy, then to the exhaustive code catalog, and finally to the value codec that raises `malformed_value`:

1. [The Shared Channel Envelope: Timeouts, Payload Validation, and Error Mapping](10-the-shared-channel-envelope-timeouts-payload-validation-and-error-mapping) — the machinery that classifies transport outcomes and assigns `timeout`/`channel_error`/`malformed_response`.
2. [Adapter Anatomy: Channel, Port, Exception, and Registration Seams](11-adapter-anatomy-channel-port-exception-and-registration-seams) — how each adapter wires `onTyped`, `mapNativeError`, and `isTypedError` to its own exception type.
3. [Failure-Code Reference: port_not_wired, channel_not_wired, timeout, malformed_response](24-failure-code-reference-port_not_wired-channel_not_wired-timeout-malformed_response) — the complete per-code catalog with triggers and recoverable values.
4. [Value Encoding Across the Channel Boundary (i32/i64/f32/f64)](8-value-encoding-across-the-channel-boundary-i32-i64-f32-f64) — the codec that raises `malformed_value` and the `malformed_response` container checks.
5. [Test Harnesses: Recording Ports, Fake Channels, and Envelope Contracts](23-test-harnesses-recording-ports-fake-channels-and-envelope-contracts) — how the offline tests that pin this taxonomy are structured.