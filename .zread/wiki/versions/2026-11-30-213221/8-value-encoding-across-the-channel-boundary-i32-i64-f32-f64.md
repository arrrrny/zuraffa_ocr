A WebAssembly scalar never crosses the platform channel as a typed object — it crosses as a **primitive the channel codec can carry**, then is reconstructed on the far side. This page documents that codec: the sealed `OcrValue` family, the `encode`/`decode` pair that translates between typed scalars and channel primitives, the **asymmetric round-trip fidelity** that results (notably that `f32` does not survive as `f32`), and where in the call path this translation actually happens. It is the contract that makes `invoke` arguments and return values survive the trip to native code and back without loss for integers and `f64`.

Sources: [ocr_value.dart](packages/zuraffa_ocr/lib/src/ocr_value.dart#L1-L64), [ocr_port.dart](packages/zuraffa_ocr/lib/src/ocr_port.dart#L22-L26)

## The Four Scalar Types and Their Wire Forms

The value family is a `sealed class OcrValue` with exactly four subclasses, and the doc comment frames its scope precisely: *"A WebAssembly scalar value crossing the platform boundary. The scaffold ships the four numeric types; the migration extends the family (reference types, vectors) without breaking the contract."* Sealing is a deliberate architectural choice — it makes the `encode` switch **exhaustive**, so adding a fifth value type is a compile error until `encode` handles it. Each subclass wraps a single Dart field: `OcrI32` and `OcrF32`/`OcrF64` wrap a `double`-or-`int` scalar, while `OcrI64` uniquely wraps a `BigInt` rather than an `int`, which is the seed of the whole encoding strategy.

Sources: [ocr_value.dart](packages/zuraffa_ocr/lib/src/ocr_value.dart#L3-L63)

The mapping from typed scalar to wire primitive is the heart of the contract, and it is not one-to-one — two distinct types collapse onto the same wire form, which is the source of the asymmetry documented later:

| Subtype | Dart field type | Encoded (wire) form | Decodes back to |
|---------|-----------------|---------------------|-----------------|
| `OcrI32` | `int value` | `int` | `OcrI32` |
| `OcrI64` | `BigInt value` | **decimal `String`** | `OcrI64` |
| `OcrF32` | `double value` | `double` | **`OcrF64`** (not `OcrF32`) |
| `OcrF64` | `double value` | `double` | `OcrF64` |

Sources: [ocr_value.dart](packages/zuraffa_ocr/lib/src/ocr_value.dart#L13-L63)

## Encode: From Typed Scalar to Channel Primitive

Encoding is a single `switch` expression on the sealed type, so the compiler forces every subtype to be handled: `OcrI32` yields its `int` directly, `OcrF32` and `OcrF64` both yield their `double` directly, and `OcrI64` yields `value.toString()` — a base-10 decimal string. The doc comment states the reason for the string form without ambiguity: *"i64 travels as a decimal string — channel payloads cannot carry a BigInt losslessly."* The platform channel codec has no 64-bit integer wire type that survives every host, and a `double` cannot represent all 64-bit integers exactly, so the only lossless carrier is text.

Sources: [ocr_value.dart](packages/zuraffa_ocr/lib/src/ocr_value.dart#L10-L18)

The reason the string form is non-negotiable is best seen through the test's chosen value: `9007199254740993`, which is `2^53 + 1`. That integer is **not representable as an IEEE-754 double** — the nearest double is `9007199254740992` — so any path that routed an `i64` through a `double` would silently corrupt it. Encoding to a decimal string sidesteps the double entirely, and the round-trip test asserts the value survives exactly.

Sources: [ocr_value_test.dart](packages/zuraffa_ocr/test/ocr_value_test.dart#L10-L18)

## Decode: From Channel Primitive Back to Typed Scalar

Decoding is a static `OcrValue.decode(Object? raw)` with a fixed **type precedence**: an `int` becomes `OcrI32`, a `double` becomes `OcrF64`, and a `String` is attempted as a `BigInt` via `BigInt.tryParse` — becoming `OcrI64` only if the parse succeeds. Anything else — a `bool`, a `List`, a `null`, or a non-numeric string — throws a non-recoverable `OcrException` with code `malformed_value`. Because Dart's `int` and `double` are distinct runtime types with no implicit promotion, the discriminator is unambiguous: `42` decodes as `OcrI32` and `42.0` decodes as `OcrF64`.

Sources: [ocr_value.dart](packages/zuraffa_ocr/lib/src/ocr_value.dart#L20-L34)

The precedence order matters for correctness, not just style. The `int` check must precede the `double` check because the wire form of `OcrI32` is a bare `int`; the `String` branch is the *only* route to an `OcrI64`, which is why an `i64` can never be sent as a bare `int` without first being stringified on the encode side. The decode contract is therefore the mirror image of encode, with one deliberate gap: there is no branch that produces an `OcrF32`, because the channel has no `f32` wire type to distinguish it from `f64`.

Sources: [ocr_value.dart](packages/zuraffa_ocr/lib/src/ocr_value.dart#L22-L34)

## Round-Trip Fidelity: The Asymmetry You Must Design Around

The most important consequence of the encode/decode pair is that **fidelity is not uniform across the four types**. Integers and `f64` round-trip losslessly, but `f32` does not — it encodes as a `double` and decodes back as an `OcrF64`, so the `f32` narrowness is a *write-side hint only* and is not recoverable from the payload. The diagram below traces each type across the boundary and marks where the type identity is preserved versus lost.

```mermaid
flowchart LR
    subgraph Dart["Dart side (caller)"]
        I32["OcrI32(int)"]
        I64["OcrI64(BigInt)"]
        F32["OcrF32(double)"]
        F64["OcrF64(double)"]
    end
    subgraph Wire["Channel payload"]
        W_INT["int"]
        W_STR["decimal String"]
        W_DBL["double"]
    end
    subgraph Back["Dart side (callee)"]
        R_I32["OcrI32"]
        R_I64["OcrI64"]
        R_F64["OcrF64"]
    end
    I32 -->|encode| W_INT -->|decode| R_I32
    I64 -->|encode| W_STR -->|decode| R_I64
    F32 -->|encode| W_DBL
    F64 -->|encode| W_DBL
    W_DBL -->|decode| R_F64
```

The practical rule for callers is: treat `OcrF32` as an **outbound-only** narrowing — if you need to distinguish "this came back as a 32-bit float" you cannot, because the decode side has no `f32` branch. The table below summarizes the fidelity contract each type honors.

| Type | Lossless round-trip? | Wire carrier | Notes |
|------|----------------------|--------------|-------|
| `OcrI32` | Yes | `int` | `int` payload always decodes to `OcrI32` |
| `OcrI64` | Yes | decimal `String` | Only route to `OcrI64`; avoids double precision loss |
| `OcrF32` | **No** | `double` | Encodes as `double`, returns as `OcrF64` |
| `OcrF64` | Yes | `double` | `double` payload always decodes to `OcrF64` |

Sources: [ocr_value.dart](packages/zuraffa_ocr/lib/src/ocr_value.dart#L13-L34), [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L134-L146)

## Where Encoding Sits in the Call Path

A subtle but load-bearing architectural fact is that **value encoding is not the envelope's job** — it lives one layer up, in the adapter's `OcrPort` implementation. The shared `PlatformOcrEnvelope.call` only validates that the payload is a `Map`, maps native error payloads to typed failures, and enforces the timeout; it returns the raw `Map<String, Object?>?` untouched. The adapter's `invoke` is what encodes outgoing args and decodes the returned `values` list, which keeps the envelope transport-focused and the value codec adapter-agnostic (all three adapters run the identical codec).

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L54-L92), [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L37-L57)

The `invoke` method is where the two directions meet: outgoing `OcrValue` args are mapped through `arg.encode()` into the `'args'` list, and the returned `result?['values']` is validated as a `List` and then mapped element-by-element through `OcrValue.decode`. The sequence below shows the full crossing for a single `invoke`, from the caller's typed args to the decoded return values.

```mermaid
sequenceDiagram
    participant Caller
    participant Port as AndroidOcrPort
    participant Envelope as PlatformOcrEnvelope
    participant Native
    Caller->>Port: invoke(id, export, args)
    Port->>Port: args.map((a) => a.encode())
    Port->>Envelope: call('invoke', {id, export, args})
    Envelope->>Native: invoke(method, args)
    Native-->>Envelope: {values: [...]} or {error: {...}}
    Envelope-->>Port: Map (or typed failure)
    Port->>Port: values.map(OcrValue.decode)
    Port-->>Caller: List<OcrValue>
```

Sources: [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L43-L56), [ios_ocr_port.dart](packages/zuraffa_ocr_ios/lib/src/ios_ocr_port.dart#L43-L56), [macos_ocr_port.dart](packages/zuraffa_ocr_macos/lib/src/macos_ocr_port.dart#L43-L56)

## Two Failure Codes, Two Layers: `malformed_value` vs `malformed_response`

Because encoding is split across two layers, malformed data surfaces as **two distinct typed failures**, and knowing which layer raised which is the key to diagnosing a bad payload. `malformed_value` is raised by `OcrValue.decode` when a *single element* cannot be turned into a scalar; `malformed_response` is raised one layer up when the *container* is wrong — either the envelope received a non-map payload, or the adapter's `invoke` found no `values` list at all.

| Failure code | Raised by | Trigger | Recoverable |
|--------------|-----------|---------|-------------|
| `malformed_value` | `OcrValue.decode` | An element is neither `int`, `double`, nor a parseable numeric `String` | `false` |
| `malformed_response` | `PlatformOcrEnvelope.call` | Payload is not a `Map` | `false` |
| `malformed_response` | Adapter `invoke` | `result['values']` is not a `List` | `false` |

Sources: [ocr_value.dart](packages/zuraffa_ocr/lib/src/ocr_value.dart#L29-L33), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L79-L85), [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L48-L55)

The `malformed_value` path is verified directly by a test that feeds `OcrValue.decode` a `List` and asserts the typed `malformed_value` failure, while the `malformed_response` container check is exercised through the adapter harness. Both are non-recoverable because a malformed payload indicates a broken contract, not a transient condition — the distinction is covered in depth in the failure taxonomy.

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L148-L156), [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L21-L36)

## Verifying the Contract Offline

The codec is verified with no platform present, which is possible precisely because encoding is pure Dart. The core `ocr_value_test.dart` asserts the three canonical cases — `i32` encodes to a bare `int`, `i64` encodes to a decimal string and decodes back to the exact `BigInt`, and `f64` encodes to a `double` — while `ocr_service_test.dart` adds a `round-trips through the channel encoding` group that pushes each type through `encode` then `decode`. The adapter suites (Android, iOS, macOS) each confirm the `invoke` path decodes a native `{'values': [42]}` payload back into an `OcrI32`, proving the codec is wired identically across all three platforms.

Sources: [ocr_value_test.dart](packages/zuraffa_ocr/test/ocr_value_test.dart#L5-L23), [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L134-L157), [ios_ocr_adapter_test.dart](packages/zuraffa_ocr_ios/test/ios_ocr_adapter_test.dart#L21-L36)

## Where to Go Next

With the value codec established, the natural progression is to see how the failures it can raise are classified, then how the envelope that carries the encoded payload is built, then how the adapter that hosts the codec is assembled:

1. [Typed Failure Taxonomy and the Recoverable Flag](9-typed-failure-taxonomy-and-the-recoverable-flag) — the meaning of `code` + `recoverable`, including `malformed_value`.
2. [The Shared Channel Envelope: Timeouts, Payload Validation, and Error Mapping](10-the-shared-channel-envelope-timeouts-payload-validation-and-error-mapping) — the layer beneath the codec that returns the raw map.
3. [Adapter Anatomy: Channel, Port, Exception, and Registration Seams](11-adapter-anatomy-channel-port-exception-and-registration-seams) — the full adapter shape that hosts `encode`/`decode`.
4. [Failure-Code Reference: port_not_wired, channel_not_wired, timeout, malformed_response](24-failure-code-reference-port_not_wired-channel_not_wired-timeout-malformed_response) — the complete code catalog.
5. [Test Harnesses: Recording Ports, Fake Channels, and Envelope Contracts](23-test-harnesses-recording-ports-fake-channels-and-envelope-contracts) — how the offline codec tests are structured.