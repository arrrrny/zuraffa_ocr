Every platform adapter in this monorepo — `zuraffa_ocr_android`, `zuraffa_ocr_ios`, and `zuraffa_ocr_macos` — is built from the **same four-file skeleton**. This page dissects that skeleton seam by seam: the **Channel** that wraps the shared transport envelope, the **Port** that implements the platform-neutral `OcrPort` contract, the **Exception** that carries the adapter's typed failure taxonomy, and the **Registration** seam that wires the port into dependency injection with a safe unwired default. The goal is structural literacy: once you can name the four seams, you can read any adapter in the repo in under a minute and know exactly where a new behavior belongs. The deep mechanics of the shared envelope live on [The Shared Channel Envelope: Timeouts, Payload Validation, and Error Mapping](10-the-shared-channel-envelope-timeouts-payload-validation-and-error-mapping); the extension recipe for a brand-new platform lives on [Injecting the Transport Seam and Extending Hooks for a New Platform](12-injecting-the-transport-seam-and-extending-hooks-for-a-new-platform).

## The Four-Seam Symmetry
The most important fact about an adapter is that it is **structurally identical to its siblings**. Each of the three platform packages ships exactly four source files under `lib/src/`, plus a barrel file that re-exports them. The names differ only by the platform prefix (`android_`, `ios_`, `macos_`); the roles are invariant. This symmetry is not accidental — it is the direct consequence of the adapter being a thin, typed veneer over one shared envelope, so the only thing that legitimately varies per platform is the **name** of the types and the **data** in the recoverable-code set.

| Seam | File (Android) | Role | Depends on |
|------|----------------|------|------------|
| **Channel** | `android_ocr_channel.dart` | Configures the shared `PlatformOcrEnvelope` with the adapter's exception factory and taxonomy | `zuraffa_ocr_platform` |
| **Port** | `android_ocr_port.dart` | Implements the `OcrPort` contract by calling the channel | `zuraffa_ocr` (core) |
| **Exception** | `android_ocr_exception.dart` | The adapter's own typed failure (`code`, `message`, `recoverable`) | none (pure Dart) |
| **Registration** | `register.dart` | Wires the port onto `GetIt` with a safe unwired default | `zuraffa` (DI) + all three above |

Sources: [zuraffa_ocr_android.dart](packages/zuraffa_ocr_android/lib/zuraffa_ocr_android.dart#L1-L9), [zuraffa_ocr_ios.dart](packages/zuraffa_ocr_ios/lib/zuraffa_ocr_ios.dart#L1-L9), [zuraffa_ocr_macos.dart](packages/zuraffa_ocr_macos/lib/zuraffa_ocr_macos.dart#L1-L9)

The diagram below shows how a single call flows through the four seams, and where the typed exception is manufactured. The consuming app never touches the channel directly — it resolves an `OcrPort` from the DI container, and every seam below that point is an implementation detail the app is insulated from.

```mermaid
flowchart TD
    App["Consuming app"] -->|resolves| GetIt["GetIt.instance<br/>&lt;OcrPort&gt;"]
    GetIt -->|registered by| Reg["Registration seam<br/>register.dart"]
    Reg -->|constructs| Port["Port seam<br/>AndroidOcrPort implements OcrPort"]
    Port -->|channel.call| Channel["Channel seam<br/>AndroidOcrChannel"]
    Channel -->|delegates to| Env["PlatformOcrEnvelope.call<br/>(shared, page 10)"]
    Env -->|invoke| Transport["ChannelInvoke<br/>(injected transport)"]
    Transport -->|native| Native["Native OCR engine"]
    Env -.->|onTyped factory| Exc["Exception seam<br/>AndroidOcrException"]
    Channel -.->|mapNativeError taxonomy| Exc
```

Sources: [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L12-L34), [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L10-L13), [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L26-L36), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L54-L92)

## The Channel Seam: A Typed Facade Over the Shared Envelope
The channel is the adapter's **transport configuration object**. It holds no calling logic of its own — instead it instantiates a `PlatformOcrEnvelope` on every `call` and hands it four closures that specialize the shared machinery to this platform. The first is `invoke`, the injected `ChannelInvoke` transport; the second is `timeout`, defaulting to thirty seconds; the third is `onTyped`, set to the adapter's exception constructor (`AndroidOcrException.new`) so the envelope never invents an exception type of its own; and the fourth pair is `mapNativeError` plus `isTypedError`, which together implement the adapter's error taxonomy and prevent double-wrapping of already-typed failures.

Sources: [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L18-L36), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L10-L25)

The taxonomy itself is expressed as **pure data**: a `static const Set<String> recoverableCodes` listing the native codes that should surface as recoverable. The `_mapNativeError` helper consults that set — a code in the set becomes `recoverable: true`, and everything else (including unknown codes) is preserved verbatim as non-recoverable. This is the entire per-platform difference between adapters: the same four strings, the same set, only the type name changes. The iOS and macOS channels are byte-for-byte identical to Android's apart from the `Ios`/`Macos` prefix.

Sources: [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L11-L16), [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L38-L43), [ios_ocr_channel.dart](packages/zuraffa_ocr_ios/lib/src/ios_ocr_channel.dart#L11-L43), [macos_ocr_channel.dart](packages/zuraffa_ocr_macos/lib/src/macos_ocr_channel.dart#L11-L43)

## The Port Seam: Implementing the OcrPort Contract
The port is the seam that actually **satisfies the platform-neutral contract**. `AndroidOcrPort implements OcrPort`, and each of the four contract methods — `isSupported`, `compile`, `invoke`, `unload` — is a thin translation from a typed Dart signature into a `channel.call(method, args)` invocation and back. `isSupported` reads the `supported` flag; `compile` binds bytes to an id and returns an `OcrModule`, falling back to the input byte length when the native side omits `byteLength`; `unload` is a fire-and-forget call. The contract these methods implement is defined once in the core package and is pure Dart, which is precisely why the port can be exercised offline against a fake channel.

Sources: [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L10-L62), [ocr_port.dart](packages/zuraffa_ocr/lib/src/ocr_port.dart#L6-L30)

The `invoke` method carries the most logic because it is the only one that crosses the value boundary in both directions. Arguments are encoded with `OcrValue.encode()` before transport, and the returned list is decoded with `OcrValue.decode()`. If the native payload carries no value list, the port throws a `malformed_response` typed failure rather than returning a malformed result. The encode/decode contract — i32 as int, i64 as a decimal string, f64 as double — is documented in depth on [Value Encoding Across the Channel Boundary (i32/i64/f32/f64)](8-value-encoding-across-the-channel-boundary-i32-i64-f32-f64); here the relevant point is that the port is the **only** seam that knows about `OcrValue` at all.

Sources: [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L37-L57), [ocr_value.dart](packages/zuraffa_ocr/lib/src/ocr_value.dart#L13-L34), [ocr_module.dart](packages/zuraffa_ocr/lib/src/ocr_module.dart#L1-L9)

## The Exception Seam: A Per-Adapter Typed Failure
The exception seam is the smallest file in the skeleton — a single `implements Exception` class carrying three fields: `code`, `message`, and a `required bool recoverable`. Its purpose is to be the **concrete type** that the channel's `onTyped` factory and `mapNativeError` hook construct, so that a failure thrown deep inside the native transport surfaces to the app as a *named, typed* exception rather than a generic `Error`. The `toString()` override renders the code and recoverable flag inline, which makes test failures and logs self-describing.

Sources: [android_ocr_exception.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_exception.dart#L1-L17), [ios_ocr_exception.dart](packages/zuraffa_ocr_ios/lib/src/ios_ocr_exception.dart#L1-L17), [macos_ocr_exception.dart](packages/zuraffa_ocr_macos/lib/src/macos_ocr_exception.dart#L1-L17)

A deliberate architectural rule governs this seam: **the core never invents an exception type of its own**. The shared envelope is parameterized by a `PlatformExceptionFactory` typedef and calls `onTyped(...)` to build failures, which means each adapter owns its exception class and the core stays exception-agnostic. This is why the core package ships its own `OcrException` for the service layer, while each adapter ships a parallel `<Platform>OcrException` for the transport layer — the two never collide because the envelope only ever produces the adapter's type. The recoverable flag's semantics are catalogued on [Typed Failure Taxonomy and the Recoverable Flag](9-typed-failure-taxonomy-and-the-recoverable-flag).

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L10-L16), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L96-L102), [ocr_exception.dart](packages/zuraffa_ocr/lib/src/ocr_exception.dart#L1-L17)

## The Registration Seam: DI Wiring with a Safe Unwired Default
The registration seam is the adapter's **public entry point** — the one function a consuming app actually calls. `registerAndroidOcrDependencies(getIt, {channel, timeout})` performs a three-way wiring decision and then registers the port as a lazy singleton. The three branches encode a deliberate safety contract: with **no channel**, it builds a channel whose `invoke` throws a typed `channel_not_wired` failure (so calls fail fast and typed instead of hanging); with a channel and **no timeout**, it uses the channel as-is; with a channel **and** a timeout, it rebuilds the channel reusing the injected `invoke` but applying the new timeout.

Sources: [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L12-L34), [ios register.dart](packages/zuraffa_ocr_ios/lib/src/register.dart#L12-L34), [macos register.dart](packages/zuraffa_ocr_macos/lib/src/register.dart#L12-L34)

The registration function is also where the **transport injection** story is realized: the app supplies a real `ChannelInvoke` (typically a native bridge call) and the adapter takes care of the rest. The README for each adapter shows the canonical wiring, and the unwired default guarantees that forgetting to inject a channel produces a typed diagnostic rather than a runtime hang.

```dart
registerAndroidOcrDependencies(
  GetIt.instance,
  channel: AndroidOcrChannel(
    invoke: (method, args) => nativeBridge.call(method, args),
  ),
);
```

Sources: [README.md](packages/zuraffa_ocr_android/README.md#L8-L27), [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L17-L34)

## Dependency Direction and the Barrel
The four seams are held together by a strict, acyclic **dependency direction** that the pubspecs enforce. Each adapter depends on the core `zuraffa_ocr` (for `OcrPort`, `OcrValue`, `OcrModule`), on `zuraffa_ocr_platform` (for the shared envelope and `ChannelInvoke` typedef), and on `zuraffa` (for `GetIt`). The platform package in turn depends only on the core — it never depends on any adapter — which keeps the envelope reusable and the adapters mutually independent. The barrel file `zuraffa_ocr_<platform>.dart` re-exports exactly the four seam files in a fixed order (register, channel, exception, port), so downstream imports are stable regardless of internal file moves.

Sources: [android pubspec.yaml](packages/zuraffa_ocr_android/pubspec.yaml#L11-L14), [platform pubspec.yaml](packages/zuraffa_ocr_platform/pubspec.yaml#L11-L13), [zuraffa_ocr_android.dart](packages/zuraffa_ocr_android/lib/zuraffa_ocr_android.dart#L5-L8)

## Cross-Platform Symmetry at a Glance
The table below makes the symmetry concrete: every row is the *same* file with a different prefix, and the only substantive per-platform variation is the recoverable-code set (identical in practice) and the type names. This is the payoff of the four-seam design — **reading one adapter is reading all three**.

| Concern | Android | iOS | macOS |
|---------|---------|-----|-------|
| Channel class | `AndroidOcrChannel` | `IosOcrChannel` | `MacosOcrChannel` |
| Port class | `AndroidOcrPort` | `IosOcrPort` | `MacosOcrPort` |
| Exception class | `AndroidOcrException` | `IosOcrException` | `MacosOcrException` |
| Register function | `registerAndroidOcrDependencies` | `registerIosOcrDependencies` | `registerMacosOcrDependencies` |
| Recoverable codes | `user_cancelled`, `api_unavailable`, `not_supported`, `timeout` | same set | same set |
| Default timeout | 30 s | 30 s | 30 s |

Sources: [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L8-L24), [ios_ocr_channel.dart](packages/zuraffa_ocr_ios/lib/src/ios_ocr_channel.dart#L8-L24), [macos_ocr_channel.dart](packages/zuraffa_ocr_macos/lib/src/macos_ocr_channel.dart#L8-L24), [ios_ocr_port.dart](packages/zuraffa_ocr_ios/lib/src/ios_ocr_port.dart#L10-L13), [macos_ocr_port.dart](packages/zuraffa_ocr_macos/lib/src/macos_ocr_port.dart#L10-L13)

## How the Seams Are Verified
The adapter test harness exercises each seam through a **fake injected channel** — no native code required. It confirms the port decodes a success payload, that a native error payload surfaces as the typed exception with the correct `recoverable` flag, that a hanging invoke surfaces the typed `timeout`, and that registering with no channel yields the typed `channel_not_wired` failure rather than a hang. This is the concrete proof that the four seams compose correctly and that the unwired default is safe. The full harness catalog — recording ports, fake channels, and envelope contracts — is on [Test Harnesses: Recording Ports, Fake Channels, and Envelope Contracts](23-test-harnesses-recording-ports-fake-channels-and-envelope-contracts).

Sources: [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L10-L86)

## Where to Go Next
Having named the four seams, the natural progression is to see how the shared envelope underneath the channel actually validates payloads, maps errors, and enforces timeouts — that is [The Shared Channel Envelope: Timeouts, Payload Validation, and Error Mapping](10-the-shared-channel-envelope-timeouts-payload-validation-and-error-mapping). To then build a *new* platform adapter from this skeleton, follow [Injecting the Transport Seam and Extending Hooks for a New Platform](12-injecting-the-transport-seam-and-extending-hooks-for-a-new-platform). For the full failure-code reference that the exception and channel seams produce, see [Failure-Code Reference: port_not_wired, channel_not_wired, timeout, malformed_response](24-failure-code-reference-port_not_wired-channel_not_wired-timeout-malformed_response).