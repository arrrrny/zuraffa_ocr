The `OcrService` is the single object application code talks to. It is a thin, stateful **facade** that sits between your business logic and the platform-neutral `OcrPort` contract, and it exists to solve three problems that a raw port cannot: it **remembers which modules are compiled**, it **rejects lifecycle mistakes before they cross the platform boundary**, and it **plugs into dependency injection** so the correct adapter is resolved for the running platform. This page dissects those three responsibilities — the registry, the guards, and the registration seam — and shows how a platform adapter's registration call completes the chain. It is the direct sequel to the port contract and lifecycle model, so read [The Ocr Port Contract and the Compile-Invoke-Unload Lifecycle](6-the-ocr-port-contract-and-the-compile-invoke-unload-lifecycle) first if the four port methods are unfamiliar.
Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L10-L17), [zuraffa_ocr.dart](packages/zuraffa_ocr/lib/zuraffa_ocr.dart#L1-L13)

## Architectural Position: A Stateful Guard Over a Stateless Port

The design rests on a deliberate asymmetry. The `OcrPort` is **stateless** — it declares `isSupported`, `compile`, `invoke`, and `unload` and knows nothing about what has already been compiled. The `OcrService` is **stateful** — it owns a private registry and enforces the ordering the port leaves implicit. Every mutating operation (`compile`, `unload`) updates that registry, and every read of a module (`call`) is gated on it. This is the classic facade pattern: a simplified, guarded surface over a lower-level contract, with the added responsibility of local bookkeeping that the underlying transport does not provide.
Sources: [ocr_port.dart](packages/zuraffa_ocr/lib/src/ocr_port.dart#L6-L30), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L13-L20)

```mermaid
flowchart TD
    App["Application code"] -->|compile / call / unload| Svc["OcrService (facade)"]
    Svc -->|owns| Reg["_modules : Map&lt;String, OcrModule&gt;"]
    Svc -->|guards| Guard["_requireCompiled / already_compiled"]
    Svc -->|delegates| Port["OcrPort (port contract)"]
    Port -.->|resolved via GetIt| Adapter["Platform adapter port<br/>(Android / iOS / macOS)"]
    Adapter -->|over| Channel["Injected platform channel"]
    Svc -.->|no port registered| Unwired["_UnwiredOcrPort → port_not_wired"]
```

The diagram above shows the two paths a call can take: the **wired path**, where the facade delegates to a real adapter port resolved from the DI container, and the **unwired path**, where a placeholder port surfaces a typed failure instead of a null dereference. The remainder of this page walks each node in turn.
Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L13-L17), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L69-L99)

## The Module Registry

The registry is a single private field: `final Map<String, OcrModule> _modules = {}`. Its keys are module identifiers, and its values are the `OcrModule` handles returned by the port at compile time. The map is the facade's **only** state, which keeps the object trivially constructible and makes its behavior fully deterministic for a given call sequence. The `OcrModule` it stores is a minimal value object — an `id` and a `byteLength` — bound to the owning engine until unloaded, and it carries no behavior of its own.
Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L14-L15), [ocr_module.dart](packages/zuraffa_ocr/lib/src/ocr_module.dart#L1-L8)

Exposure of the registry is deliberately read-only. The public getter `compiledModules` returns `Set.unmodifiable(_modules.keys)`, so callers can inspect which modules are live (for diagnostics, UI state, or teardown logic) but can never mutate the facade's internal bookkeeping. This is the first of the facade's **encapsulation guarantees**: the registry is authoritative, and no external code can desynchronize it from the real engine state.
Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L19-L20)

The registry is mutated in exactly two places, and both mutations are paired with a port call so the local view and the remote reality stay aligned:

| Operation | Registry effect | Port call | Ordering |
|-----------|-----------------|-----------|----------|
| `compile` | inserts `id → module` **after** the port returns | `port.compile` first | port succeeds, then record |
| `unload` | removes `id` **after** the port releases | `port.unload` first | port succeeds, then forget |
| `call` | none (read-only gate) | `port.invoke` | guard, then delegate |

The ordering matters: the facade records a module only once the port has confirmed compilation, and forgets it only once the port has confirmed release. A port that throws leaves the registry untouched, so the local state never claims a module that the engine does not actually hold.
Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L24-L53)

## Lifecycle Guards: Turning Mistakes Into Typed Failures

The facade's second responsibility is to convert **lifecycle mistakes** into typed `OcrException` failures *before* they reach the platform. There are exactly two guards, and both produce a non-recoverable failure — a lifecycle violation is a programming error, not a transient condition a retry could fix.

The first guard lives inside `compile`. If the id is already present in the registry, the facade throws `already_compiled` with the message *"Module ... is already compiled — unload it first."* This prevents the silent double-compilation that would otherwise leak a native module handle. The second guard is the private `_requireCompiled` helper, invoked at the top of both `call` and `unload`. If the id is absent, it throws `not_compiled` with *"Module ... is not compiled — call compile() first."* This is what makes `call` safe to invoke speculatively: an unknown id fails locally and cheaply rather than round-tripping to the platform.
Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L24-L38), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L55-L63)

```mermaid
stateDiagram-v2
    [*] --> Unregistered
    Unregistered --> Compiled: compile(id) succeeds
    Compiled --> Compiled: compile(id) again → already_compiled
    Compiled --> Compiled: call(id) → port.invoke
    Compiled --> Unregistered: unload(id) succeeds
    Unregistered --> Unregistered: call/unload(id) → not_compiled
```

The state diagram above is the complete lifecycle the facade enforces. Note that the two failure transitions are **self-loops** — a rejected call leaves the module exactly as it was, so a caller that mistakenly invokes before compiling can simply compile and retry without any cleanup. The `supported()` method is intentionally *not* guarded: it is a capability query about the host platform, independent of any module, and delegates straight to the port.
Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L22-L22), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L40-L53)

Both guards construct `OcrException` with `recoverable: false`. The exception type itself is a plain value object — a `code`, a `message`, and the `recoverable` flag — shared across the whole package so that callers can branch on `code` uniformly. The facade-level codes (`already_compiled`, `not_compiled`) are distinct from transport-level codes, which is what lets an application distinguish "I misused the API" from "the platform failed."
Sources: [ocr_exception.dart](packages/zuraffa_ocr/lib/src/ocr_exception.dart#L1-L16), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L28-L34)

## DI Registration and the Unwired Placeholder

The third responsibility is integration with the `zuraffa` DI container (`GetIt`). The top-level function `registerOcrDependencies(GetIt getIt, {OcrPort? port})` registers `OcrService` as a **lazy singleton**, resolving its port with a three-tier fallback. First, an explicitly passed `port` wins. Second, if no port is passed but an `OcrPort` is already registered in the container (which is what a platform adapter does), that registered port is used. Third, if neither exists, the service is constructed over a `const _UnwiredOcrPort()` placeholder. This fallback chain is what makes the facade **adapter-agnostic**: the core package never imports an adapter; it simply asks the container.
Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L101-L120)

The `_UnwiredOcrPort` is the linchpin of the "no null dereference" guarantee. It is a private `implements OcrPort` whose every method routes through a single `_unwired()` helper that throws a `const OcrException('port_not_wired', ...)`. Because it satisfies the full port contract, the service constructs and resolves normally even with no adapter present — but the *moment* any operation is attempted, the caller receives a typed, non-recoverable `port_not_wired` failure with an actionable message telling them to wire the platform adapter. This converts a would-be `null` crash at resolve time into a diagnosable error at call time.
Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L66-L99)

```mermaid
flowchart LR
    Reg["registerOcrDependencies(getIt)"] --> Q1{"port passed?"}
    Q1 -->|yes| Use1["use passed port"]
    Q1 -->|no| Q2{"OcrPort registered<br/>in getIt?"}
    Q2 -->|yes| Use2["getIt&lt;OcrPort&gt;()"]
    Q2 -->|no| Unwired["_UnwiredOcrPort"]
    Use1 --> Svc["OcrService (lazy singleton)"]
    Use2 --> Svc
    Unwired --> Svc
    Svc -->|any call, no adapter| Fail["OcrException: port_not_wired"]
```

### Completing the Chain: The Adapter Registration Seam

The fallback to a container-registered `OcrPort` is only useful because each platform adapter package registers one. The Android adapter's `registerAndroidOcrDependencies(getIt, {channel, timeout})` builds a wired channel (or a `channel_not_wired` throwing stub when none is injected) and then calls `getIt.registerLazySingleton<OcrPort>(() => AndroidOcrPort(channel: wired))`. The iOS and macOS adapters mirror this exactly with their own channel and port types. The intended wiring order is therefore: **adapter first, facade second** — the adapter populates the `OcrPort` slot, and a subsequent `registerOcrDependencies(getIt)` picks it up automatically. Alternatively, a caller can bypass the container entirely and pass `port:` directly, which is the pattern the tests and the README's direct-construction example use.
Sources: [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L8-L35), [register.dart](packages/zuraffa_ocr_ios/lib/src/register.dart#L8-L35), [README.md](packages/zuraffa_ocr/README.md#L10-L22)

| Registration call | Registers | Port source | Failure when unwired |
|-------------------|-----------|-------------|----------------------|
| `registerAndroidOcrDependencies(getIt, ...)` | `OcrPort` → `AndroidOcrPort` | injected channel | `channel_not_wired` |
| `registerIosOcrDependencies(getIt, ...)` | `OcrPort` → `IosOcrPort` | injected channel | `channel_not_wired` |
| `registerMacosOcrDependencies(getIt, ...)` | `OcrPort` → `MacosOcrPort` | injected channel | `channel_not_wired` |
| `registerOcrDependencies(getIt, ...)` | `OcrService` (lazy) | passed port → registered port → placeholder | `port_not_wired` |

The two failure codes are complementary layers of the same defense: `channel_not_wired` fires when an adapter exists but has no transport, while `port_not_wired` fires when no adapter was registered at all. Together they guarantee that an incompletely wired application always fails with a *typed, code-bearing* exception rather than a runtime null error.
Sources: [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L17-L31), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L72-L77)

## Verifying the Facade in Isolation

The facade is tested without any platform by using a `_RecordingPort` — a hand-written `OcrPort` that appends each method call to a `calls` list and returns canned values. This lets a single test assert both the **routing** (the port saw `invoke:demo:run`) and the **guarding** (calling before compiling throws `not_compiled`, double compile throws `already_compiled`, unload removes the module and makes further calls fail). The DI path is tested by resetting `GetIt.instance` and calling `registerOcrDependencies` with and without a port, asserting `port_not_wired` in the former case and successful `supported()` in the latter. This harness is the offline, deterministic counterpart to the platform envelope tests.
Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L8-L40), [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L52-L131)

## Where to Go Next

With the facade understood, the natural next step is the encoding contract that the facade's `call` forwards: [Value Encoding Across the Channel Boundary (i32/i64/f32/f64)](8-value-encoding-across-the-channel-boundary-i32-i64-f32-f64) explains how `OcrValue` subclasses serialize into channel primitives. For the full set of failure codes the facade can surface alongside the transport's, see [Typed Failure Taxonomy and the Recoverable Flag](9-typed-failure-taxonomy-and-the-recoverable-flag), and for how an adapter's channel actually produces those transport failures, continue to [Adapter Anatomy: Channel, Port, Exception, and Registration Seams](11-adapter-anatomy-channel-port-exception-and-registration-seams). To see the facade wired end-to-end in a running app, pair this page with [Installing the Package and Wiring a Platform Adapter](4-installing-the-package-and-wiring-a-platform-adapter).