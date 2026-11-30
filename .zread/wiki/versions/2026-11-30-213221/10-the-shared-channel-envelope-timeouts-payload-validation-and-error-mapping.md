Every native platform call in the Zuraffa OCR family — Android, iOS, and macOS alike — funnels through a single **transport envelope** called `PlatformOcrEnvelope`. This page dissects that envelope as the one place where three cross-cutting concerns are resolved before any adapter-specific logic runs: **wall-clock timeout enforcement**, **success-versus-error payload validation**, and **error mapping into the calling adapter's own typed exception family**. The envelope is deliberately agnostic about *which* exception type it produces; it accepts a set of injected hooks and delegates all taxonomy decisions back to the adapter, making the envelope a pure mechanism and each adapter a pure data set. Understanding this seam is prerequisite to reading how individual adapters are assembled, which is covered in [Adapter Anatomy: Channel, Port, Exception, and Registration Seams](11-adapter-anatomy-channel-port-exception-and-registration-seams).

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L34-L52), [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L5-L7)

## The Four Injection Seams

The envelope never invents an exception type of its own. Instead, its `const` constructor requires two collaborators and accepts two optional hooks, each expressed as a top-level `typedef` so adapters can supply plain functions or tear-offs. This design keeps the envelope free of any dependency on the core `zuraffa_ocr` package — it depends only on `dart:async` — which is why it can live in the leaf `zuraffa_ocr_platform` package and be re-exported through a five-line barrel library.

The following diagram shows how a calling adapter wires its own types into the four seams, and how a native call transits the envelope:

```mermaid
flowchart LR
    A["Adapter.call(method, args)"] --> B["PlatformOcrEnvelope.call"]
    B --> C{"invoke via ChannelInvoke"}
    C -->|success map| D["decode payload"]
    C -->|throws| E{"isTypedError?"}
    C -->|past timeout| F["onTyped('timeout', recoverable:true)"]
    D -->|has 'error' map| G["mapNativeError or onTyped fallback"]
    D -->|clean map| H["return Map"]
    E -->|yes| I["rethrow unchanged"]
    E -->|no| J["onTyped('channel_error', recoverable:false)"]
    G --> K["adapter typed exception"]
    F --> K
    J --> K
```

The table below enumerates each seam, its `typedef` signature, whether it is required, and the exact role it plays.

| Seam | Typedef | Required | Role |
|------|---------|----------|------|
| `invoke` | `ChannelInvoke` | yes | The injected transport call `(method, args) → FutureOr<Object?>` supplied by the app or native shell |
| `onTyped` | `PlatformExceptionFactory` | yes | Builds the adapter's own typed exception from `(code, message, recoverable)` |
| `mapNativeError` | `PlatformErrorMapper` | no | Maps a native error `code` to a typed exception, or returns `null` to fall through |
| `isTypedError` | `TypedErrorPredicate` | no | Recognizes the adapter's typed exceptions so they pass through without double wrapping |
| `timeout` | `Duration` | no (default 30s) | The wall-clock window enforced around `invoke` |

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L3-L25), [zuraffa_ocr_platform.dart](packages/zuraffa_ocr_platform/lib/zuraffa_ocr_platform.dart#L1-L5)

## Timeout Enforcement via a Private Sentinel

Timeout handling is the envelope's most subtle responsibility because it must convert an *elapsed deadline* into a *typed, recoverable failure* without ever leaking an internal control-flow signal. The envelope achieves this with a private sentinel exception, `_EnvelopeTimeout`, that is thrown only from the `onTimeout` callback of `Future.timeout`. The `call` method wraps the injected `invoke` in `Future.sync` — which normalizes both synchronous throws and returned futures into a single `Future` — then applies `.timeout(timeout, onTimeout: () => throw const _EnvelopeTimeout())`.

The `catch` clauses are ordered with precision: the `on _EnvelopeTimeout` clause runs first and translates the sentinel into `onTyped('timeout', …, recoverable: true)`; the general `catch (e)` clause handles everything else. Because the sentinel is a private class that never escapes `call`, callers can never observe it — they only ever see the adapter's typed `timeout` failure. The recoverable flag is hard-coded to `true` for timeouts, reflecting that a slow call is a transient condition the caller may retry.

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L27-L32), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L54-L77)

## Payload Validation: The Three-Way Branch

Once `invoke` returns, the envelope classifies the raw `Object?` into exactly three outcomes, and this classification is the heart of payload validation. A `null` return is treated as a legitimate empty success and short-circuits to `null`. Any non-`Map` value is rejected as `malformed_response` with `recoverable: false`, since a structurally invalid payload signals a broken contract rather than a transient fault. A `Map` is copied into a typed `Map<String, Object?>` and inspected for an `error` key: if that key holds a `Map`, the payload is a native error envelope and is routed to error mapping; otherwise the clean map is returned to the caller as the success result.

```mermaid
flowchart TD
    S["raw = await invoke(...)"] --> N{"raw == null?"}
    N -->|yes| R1["return null"]
    N -->|no| M{"raw is Map?"}
    M -->|no| E1["malformed_response, recoverable:false"]
    M -->|yes| C["result = Map.from(raw)"]
    C --> H{"result['error'] is Map?"}
    H -->|yes| T["_typedError(error map)"]
    H -->|no| R2["return result"]
```

This three-way structure means the *shape* of the payload alone determines control flow, and the envelope's own `malformed_response` code is distinct from the value-level `malformed_value` produced during scalar decoding (see [Value Encoding Across the Channel Boundary (i32/i64/f32/f64)](8-value-encoding-across-the-channel-boundary-i32-i64-f32-f64)). The envelope validates the *container*; value decoding validates the *contents*.

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L78-L92)

## Error Mapping and the Recoverable Flag

Error mapping is a two-stage fallback. When a native error map is present, `_typedError` extracts `code` (defaulting to `'unknown'`) and `message` (defaulting to `''`), then first offers the pair to the optional `mapNativeError` hook. If that hook returns a non-null exception, it is thrown directly — this is how an adapter injects its own recoverability taxonomy. If the hook is absent or returns `null`, the envelope falls back to `onTyped(code, message, recoverable: false)`, ensuring every native code produces *some* typed failure and unknown codes degrade safely to non-recoverable.

The transport-level `catch` clause applies the same philosophy in reverse: before wrapping a thrown error as `channel_error` (non-recoverable), it consults `isTypedError`. If the predicate recognizes the error as one of the adapter's own typed exceptions, it is `rethrow`-n unchanged, preventing double wrapping. The table below contrasts the four terminal outcomes the envelope can produce.

| Outcome | Trigger | Code | Recoverable |
|---------|---------|------|-------------|
| Success | `invoke` returns a clean map | — | — |
| Empty success | `invoke` returns `null` | — | — |
| Timeout | deadline elapses | `timeout` | `true` |
| Malformed container | non-map, non-null payload | `malformed_response` | `false` |
| Transport failure | `invoke` throws unrecognized error | `channel_error` | `false` |
| Mapped native error | error map + `mapNativeError` hit | adapter-defined | adapter-defined |
| Unmapped native error | error map, no mapping | native `code` | `false` |
| Pass-through | `isTypedError` recognizes throw | preserved | preserved |

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L70-L102)

## The Adapter as a Pure Data Set

The envelope's payoff is visible in how little code an adapter needs. `AndroidOcrChannel` supplies the four seams as pure declarations: `AndroidOcrException.new` as the `onTyped` factory, a static `_mapNativeError` that consults a `const Set<String> recoverableCodes`, and an `isTypedError` tear-off that type-tests `AndroidOcrException`. The `recoverableCodes` set — `user_cancelled`, `api_unavailable`, `not_supported`, `timeout` — is the entire recoverability policy, expressed as data. Every other code, including unknown ones, is preserved verbatim as non-recoverable. The iOS and macOS channels follow the identical pattern, each instantiating `PlatformOcrEnvelope` at line 30 of their respective channel files, confirming the envelope is genuinely shared rather than duplicated.

```mermaid
flowchart TB
    subgraph Core["zuraffa_ocr_platform (mechanism)"]
        ENV["PlatformOcrEnvelope"]
    end
    subgraph Adapters["Adapters (data)"]
        A["AndroidOcrChannel\nrecoverableCodes set"]
        I["IosOcrChannel"]
        M["MacosOcrChannel"]
    end
    A --> ENV
    I --> ENV
    M --> ENV
```

Sources: [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L8-L44), [android_ocr_exception.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_exception.dart#L1-L17)

## Contract Evidence from the Test Harness

The envelope's contract is pinned by six offline tests that double as executable specification, each constructing an envelope with fake `invoke` closures and a local `_EnvelopeFailure` factory. The suite verifies success decoding, taxonomy-routed native errors, the unmapped-code fallback to the adapter factory (asserting `recoverable` is `false`), the past-timeout path (asserting `recoverable` is `true` via a never-completing `Completer`), the `malformed_response` rejection of a list payload, and the pass-through of an already-typed `_Typed` failure. These tests are the authoritative reference for the envelope's observable behavior and require no native runtime, which is why they run under plain `dart test` as described in [Running the Suite Offline with `dart test`](5-running-the-suite-offline-with-dart-test).

Sources: [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L29-L122)

## Where to Go Next

Having established the shared mechanism, the natural progression is to see how each adapter assembles its channel, port, exception, and registration seams around this envelope in [Adapter Anatomy: Channel, Port, Exception, and Registration Seams](11-adapter-anatomy-channel-port-exception-and-registration-seams). To learn how to supply your own `ChannelInvoke` transport and extend the hooks for a brand-new platform, continue to [Injecting the Transport Seam and Extending Hooks for a New Platform](12-injecting-the-transport-seam-and-extending-hooks-for-a-new-platform). For a quick lookup of every code the envelope can emit, see [Failure-Code Reference: port_not_wired, channel_not_wired, timeout, malformed_response](24-failure-code-reference-port_not_wired-channel_not_wired-timeout-malformed_response).