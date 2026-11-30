This page is the constructive counterpart to [Adapter Anatomy: Channel, Port, Exception, and Registration Seams](11-adapter-anatomy-channel-port-exception-and-registration-seams). Where that page dissects an existing adapter, this one treats the adapter as a **template to be instantiated**: it isolates the single injection point (`ChannelInvoke`), enumerates the four hooks the shared envelope exposes, and walks through producing a new federated platform package that plugs into the same machinery. The scope is deliberately narrow — the seam contract, the hook surface, the five-file adapter skeleton, the two-layer registration fallback, and the offline verification path. Failure-code semantics live in [Failure-Code Reference](24-failure-code-reference-port_not_wired-channel_not_wired-timeout-malformed_response); the envelope internals live in [The Shared Channel Envelope](10-the-shared-channel-envelope-timeouts-payload-validation-and-error-mapping).

## The Transport Seam: One Function Type as the Single Injection Point
The entire transport abstraction reduces to a single **function typedef**, `ChannelInvoke`, declared in the platform package: `FutureOr<Object?> Function(String method, Map<String, Object?> args)`. This is the seam. The core `OcrPort` is pure Dart and knows nothing about channels; the envelope knows nothing about *which* platform it runs on; only this function value carries the platform-specific reality of how a method call and its argument map cross into native code. Because it returns `FutureOr`, the same seam accommodates a synchronous fake in tests and a genuinely asynchronous `MethodChannel` in production without any adapter change. The `FutureOr` widening is what makes the offline test path in [Running the Suite Offline with `dart test`](5-running-the-suite-offline-with-dart-test) possible at all.

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L3-L8)

The seam is injected at exactly one location per adapter — the channel constructor's `invoke` field — and every call the port makes funnels through it. The channel never interprets the method name or the argument map; it forwards them verbatim to `PlatformOcrEnvelope.call`, which wraps the invocation in timeout handling, payload validation, and error mapping. This means the *only* thing a new platform must supply to become functional is a value of type `ChannelInvoke`; everything else in the adapter is declarative data and typed-exception plumbing layered over that one function.

Sources: [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L18-L36)

```mermaid
graph LR
    subgraph Core["zuraffa_ocr (pure Dart)"]
        Port["OcrPort<br/>isSupported / compile / invoke / unload"]
    end
    subgraph Platform["zuraffa_ocr_platform"]
        Env["PlatformOcrEnvelope.call"]
        Seam["ChannelInvoke<br/>(the injection point)"]
    end
    subgraph Adapter["zuraffa_ocr_&lt;platform&gt;"]
        Channel["&lt;Platform&gt;OcrChannel"]
        PortImpl["&lt;Platform&gt;OcrPort"]
    end
    App["Consuming app / native shell"]
    PortImpl -->|implements| Port
    PortImpl -->|calls| Channel
    Channel -->|wraps| Env
    Env -->|invokes| Seam
    App -->|supplies the function value| Seam
```

## The Four Extension Hooks of the Envelope
`PlatformOcrEnvelope` is deliberately hook-driven: its constructor takes the required seam plus a set of optional callbacks that let each adapter inject its own **failure taxonomy** without the envelope ever naming a concrete exception type. There are exactly four hooks beyond the seam, and understanding their division of labor is the prerequisite for extending them correctly. The `onTyped` factory is *required* because the envelope must always be able to construct *something* typed; the other three are optional and each degrades gracefully when omitted.

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L10-L52)

| Hook | Type | Required | Role | When it fires |
|------|------|----------|------|---------------|
| `invoke` | `ChannelInvoke` | yes | The transport seam — the actual platform call | Every `call` |
| `onTyped` | `PlatformExceptionFactory` | yes | Builds the adapter's own typed exception; the core never invents one | Timeout, channel error, malformed payload, unmapped native code |
| `mapNativeError` | `PlatformErrorMapper` | no | Taxonomy hook: map a native `code` to a typed failure, or return `null` to fall through | When the payload carries an `error` map |
| `isTypedError` | `TypedErrorPredicate` | no | Recognizes the adapter's typed exceptions so a typed failure thrown *inside* the seam passes through without double-wrapping | When the seam throws |

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L10-L25)

The interplay between `mapNativeError` and `onTyped` is the subtle part. When a native error payload arrives, `_typedError` first offers the code to `mapNativeError`; if that returns a non-null exception it is thrown, but if it returns `null` the envelope falls back to `onTyped(code, message, recoverable: false)`. This two-stage resolution is what lets an adapter classify *known* native codes as recoverable while still surfacing *unknown* codes verbatim as non-recoverable — the taxonomy is a pure data set, not a closed enumeration. The `isTypedError` predicate closes the loop in the other direction: a typed exception raised by the seam itself (for example the `channel_not_wired` stub) is recognized and rethrown untouched rather than being re-wrapped as a generic `channel_error`.

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L70-L102)

## Anatomy of a New Platform Adapter: Five Files
Instantiating the template for a new platform means producing a package with a fixed five-file shape (four source files plus a barrel), each file mapping to exactly one concern. The three existing adapters — Android, iOS, macOS — are byte-for-byte identical modulo the platform name, which is the strongest possible evidence that the shape is a genuine template rather than an accident of one implementation. The dependency direction is fixed by the pubspecs: an adapter depends on both `zuraffa_ocr` (for `OcrPort`) and `zuraffa_ocr_platform` (for the envelope and the `ChannelInvoke` typedef), while the platform package depends only on core.

Sources: [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L1-L44), [ios_ocr_channel.dart](packages/zuraffa_ocr_ios/lib/src/ios_ocr_channel.dart#L1-L44), [macos_ocr_channel.dart](packages/zuraffa_ocr_macos/lib/src/macos_ocr_channel.dart#L1-L44)

| File | Concern | Template content |
|------|---------|------------------|
| `<platform>_ocr_exception.dart` | Typed failure | A class with `code`, `message`, `recoverable` and a `toString` |
| `<platform>_ocr_channel.dart` | Seam wrapper | `recoverableCodes` set + `call` delegating to `PlatformOcrEnvelope` with the four hooks |
| `<platform>_ocr_port.dart` | Port impl | `implements OcrPort`, one `channel.call` per method, `malformed_response` guard on `invoke` |
| `register.dart` | DI seam | `register<Platform>OcrDependencies(getIt, {channel, timeout})` with three-way wiring |
| `zuraffa_ocr_<platform>.dart` | Barrel | `export` of the four files above |

Sources: [zuraffa_ocr_android.dart](packages/zuraffa_ocr_android/lib/zuraffa_ocr_android.dart#L1-L9), [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L10-L63)

The port file carries one non-obvious responsibility beyond delegation: the `invoke` method must guard against a missing value list and raise a typed `malformed_response` itself, because the envelope only validates that the *top-level* payload is a map — it cannot know that a successful `invoke` payload is contractually required to contain a `values` list. This is a per-method invariant that lives in the port, not the envelope.

Sources: [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L37-L57)

## Step by Step: Injecting the Seam and Registering
The following flowchart traces the exact sequence for standing up a new platform, from defining the seam value to resolving a working `OcrService`. It mirrors the wiring precedence encoded in the `register.dart` nested ternary and the fallback chain in the core `registerOcrDependencies`.

```mermaid
flowchart TD
    A["Define &lt;Platform&gt;OcrException"] --> B["Define &lt;Platform&gt;OcrChannel<br/>recoverableCodes + 4 hooks"]
    B --> C["Implement &lt;Platform&gt;OcrPort<br/>over channel.call"]
    C --> D["Write register&lt;Platform&gt;OcrDependencies"]
    D --> E{"channel injected?"}
    E -- no --> F["Wire stub channel<br/>throws channel_not_wired"]
    E -- yes --> G{"timeout injected?"}
    G -- no --> H["Use channel as-is"]
    G -- yes --> I["Rebuild channel<br/>preserve invoke, apply timeout"]
    F --> J["registerLazySingleton&lt;OcrPort&gt;"]
    H --> J
    I --> J
    J --> K["registerOcrDependencies(getIt)<br/>falls back to GetIt OcrPort"]
    K --> L{"OcrPort registered?"}
    L -- yes --> M["OcrService over real port"]
    L -- no --> N["_UnwiredOcrPort<br/>throws port_not_wired"]
```

The registration function's three-way branch is the crux of the injection contract. When no channel is supplied, it does not fail at registration time — it wires a stub `ChannelInvoke` that throws a typed `channel_not_wired` on every call, so the failure surfaces at *use* time with a precise, actionable message. When a channel *is* supplied but a `timeout` override is also present, the function rebuilds the channel preserving the original `invoke` while applying the new `timeout`, rather than mutating the caller's instance. This immutability-preserving rebuild is why the channel is `const`-constructible and safe to share.

Sources: [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L12-L35)

## The Two-Layer Registration Seam and Its Failure Fallbacks
There are two independent registration seams, and keeping them distinct is essential to reasoning about failure modes. The **adapter seam** (`register<Platform>OcrDependencies`) registers an `OcrPort` over a wired channel and produces `channel_not_wired` when the seam value is absent. The **core seam** (`registerOcrDependencies`) registers the `OcrService`, resolving its port by preferring an explicitly passed port, then falling back to whatever `OcrPort` is already registered in GetIt, and finally to a `_UnwiredOcrPort` placeholder that raises `port_not_wired`. The two failures are therefore orthogonal: `channel_not_wired` means the adapter exists but its transport was never injected; `port_not_wired` means no adapter was registered at all.

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L66-L120)

| Layer | Function | Registers | Fallback when unwired | Failure code |
|-------|----------|-----------|-----------------------|--------------|
| Adapter | `register<Platform>OcrDependencies` | `OcrPort` | Stub channel throwing on call | `channel_not_wired` |
| Core | `registerOcrDependencies` | `OcrService` | `_UnwiredOcrPort` placeholder | `port_not_wired` |

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L66-L120), [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L17-L34)

This layered fallback design means a partially wired application never crashes with a null dereference at resolve time — it resolves cleanly and surfaces a typed, recoverable-flagged failure at the first actual operation. The placeholder is a `const` singleton, so the unwired path allocates nothing and remains trivially testable.

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L69-L99)

## Extending the Taxonomy Hooks for a New Platform
The only genuinely platform-specific *decision* a new adapter makes is its **recoverable-code taxonomy** — the set of native codes that should surface as recoverable. Everything else is mechanical. The template encodes this as a `static const Set<String> recoverableCodes`, and the `_mapNativeError` hook consults it via `recoverableCodes.contains(code)`, defaulting every unlisted code (including unknown ones) to non-recoverable while preserving the code verbatim. To retune a platform's taxonomy you edit only this data set; the envelope, port, and registration logic are untouched.

Sources: [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L9-L16)

| Concern | Android template | What a new platform changes |
|---------|------------------|-----------------------------|
| Recoverable codes | `{user_cancelled, api_unavailable, not_supported, timeout}` | Replace with the platform's native code set |
| Exception factory | `AndroidOcrException.new` | `<Platform>OcrException.new` |
| Typed predicate | `error is AndroidOcrException` | `error is <Platform>OcrException` |
| Mapper | `recoverableCodes.contains(code)` | Same expression, new data set |

Sources: [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L11-L43)

The `isTypedError` predicate and the `onTyped` factory must always reference the *same* concrete exception type — the predicate recognizes what the factory builds. If they diverge, a typed failure thrown inside the seam (such as the `channel_not_wired` stub) would fail the predicate and be re-wrapped as a generic `channel_error`, corrupting the taxonomy. This coupling is the single invariant a new adapter author must preserve when filling in the template.

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L70-L77)

## Verifying the Seam Offline with Fake Channels
Because the seam is a plain function value, the entire adapter is verifiable without a device or a native shell — the test suite injects fake `ChannelInvoke` closures that return canned maps, throw typed exceptions, or hang past the timeout. The adapter test exercises all four envelope behaviors (success decode, taxonomy mapping, timeout, unwired) against a fake channel, and the platform test pins the envelope contract itself using a neutral `_EnvelopeFailure` factory. This is the concrete payoff of the seam design: the transport is a mockable value, so the offline suite in [Test Harnesses: Recording Ports, Fake Channels, and Envelope Contracts](23-test-harnesses-recording-ports-fake-channels-and-envelope-contracts) runs with `dart test` and no platform channel at all.

Sources: [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L10-L84), [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L21-L122)

A new platform's test file is therefore a near-copy of the Android harness with the type names swapped: a success case per port method, a native-error case asserting the mapped code and `recoverable` flag, a `Completer`-based timeout case, and an unwired-registration case asserting `channel_not_wired`. The timeout case relies on the `FutureOr` seam accepting a never-completing future, which the envelope converts to a typed recoverable `timeout` via its private `_EnvelopeTimeout` sentinel.

Sources: [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L55-L84), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L27-L69)

## Where to Go Next
Having internalized the seam and the hook surface, continue with [The Ocr Port Contract and the Compile-Invoke-Unload Lifecycle](6-the-ocr-port-contract-and-the-compile-invoke-unload-lifecycle) to see the port methods the adapter implements in full contract detail, then [Ocr Service Facade: Module Registry, Lifecycle Guards, and DI Registration](7-ocr-service-facade-module-registry-lifecycle-guards-and-di-registration) for the second registration layer that consumes the adapter's `OcrPort`. For the exact meaning of every code the hooks can emit, consult [Failure-Code Reference](24-failure-code-reference-port_not_wired-channel_not_wired-timeout-malformed_response). To understand how these adapter packages are versioned and published together, proceed to [Mono-Version Policy and the Publish Branch Pipeline](17-mono-version-policy-and-the-publish-branch-pipeline).