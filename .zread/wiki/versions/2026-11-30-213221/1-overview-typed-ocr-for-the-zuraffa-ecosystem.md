This page is your entry point to `zuraffa_ocr`, a monorepo that adds **typed Optical Character Recognition** to the Zuraffa ecosystem. It explains *what* the project is, *why* it is split into five packages, and *how* the pieces fit together — at a level a beginner can absorb before diving into any single contract. It deliberately stops short of the mechanics (the compile-invoke-unload lifecycle, the channel envelope, the failure-code catalogue); those live on their own pages linked at the end.

Sources: [README.md](README.md#L14-L19), [zuraffa_ocr.dart](packages/zuraffa_ocr/lib/zuraffa_ocr.dart#L1-L7)

## What This Project Is

`zuraffa_ocr` provides a **pure-Dart port**, a **recognition lifecycle**, and **typed failures** that sit behind an **injected platform channel** with federated per-platform adapters. The design goal is that the app-facing contract stays platform-neutral and testable offline, while the actual transport (the call into native OCR) is supplied from outside and wrapped in a shared envelope. The project is built on the [Zuraffa](https://pub.dev/packages/zuraffa) framework as part of the `zuraffa-native` package family (EPIC #214), and it is versioned as a single unit across all packages.

Sources: [README.md](README.md#L14-L19), [pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L1-L12)

The single most important idea for a newcomer is the **inversion of transport**: the core packages never open a platform channel themselves. Instead they define a port and a facade, and a platform adapter (Android, iOS, macOS) implements that port over a channel that the consuming app injects. This is why the test suite runs entirely offline with fake channels and recording ports — no device or emulator is required to exercise the contracts.

Sources: [ocr_port.dart](packages/zuraffa_ocr/lib/src/ocr_port.dart#L6-L13), [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L8-L40)

## The Five-Package Split

The monorepo is a **federated plugin**: one app-facing package, one shared-envelope core, and three platform adapters. Each package carries the same mono-version (`7.6.1`), the same SDK floor (`^3.11.0`), and the same `zuraffa` dependency, so they always resolve and publish together.

| Package | Role | Depends on |
| --- | --- | --- |
| [`zuraffa_ocr`](packages/zuraffa_ocr/) | App-facing: `OcrPort`, `OcrService`, typed failures, DI registration | `zuraffa` |
| [`zuraffa_ocr_platform`](packages/zuraffa_ocr_platform/) | Shared channel-envelope core over an injected channel | `zuraffa`, `zuraffa_ocr` |
| [`zuraffa_ocr_android`](packages/zuraffa_ocr_android/) | Android adapter (typed taxonomy over the injected channel) | `zuraffa_ocr`, `zuraffa_ocr_platform` |
| [`zuraffa_ocr_ios`](packages/zuraffa_ocr_ios/) | iOS adapter (typed taxonomy over the injected channel) | `zuraffa_ocr`, `zuraffa_ocr_platform` |
| [`zuraffa_ocr_macos`](packages/zuraffa_ocr_macos/) | macOS adapter (typed taxonomy over the injected channel) | `zuraffa_ocr`, `zuraffa_ocr_platform` |

Sources: [README.md](README.md#L21-L33), [zuraffa_ocr/pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L1-L19), [zuraffa_ocr_ios/pubspec.yaml](packages/zuraffa_ocr_ios/pubspec.yaml#L11-L14)

The repository layout mirrors that split directly — each package is a self-contained `lib/` + `test/` + `example/` unit, and the app-facing package exposes a single barrel file that re-exports every public source file.

```
zuraffa_ocr/                         # monorepo root
├── packages/
│   ├── zuraffa_ocr/                 # app-facing port + service + values
│   │   ├── lib/
│   │   │   ├── zuraffa_ocr.dart     # barrel: exports all src/*
│   │   │   └── src/
│   │   │       ├── ocr_port.dart    #   the abstract port
│   │   │       ├── ocr_service.dart #   the facade + DI registration
│   │   │       ├── ocr_value.dart   #   typed scalar values
│   │   │       ├── ocr_exception.dart
│   │   │       └── ocr_module.dart
│   │   └── test/                    # offline harness (recording port)
│   ├── zuraffa_ocr_platform/        # shared PlatformOcrEnvelope
│   │   └── lib/src/platform_ocr_envelope.dart
│   ├── zuraffa_ocr_android/         # channel + exception + port + register
│   ├── zuraffa_ocr_ios/             # channel + exception + port + register
│   └── zuraffa_ocr_macos/           # channel + exception + port + register
├── scripts/                         # publish pipeline (mono-version)
└── specs/                           # spec-driven development records
```

Sources: [get_dir_structure: packages](packages), [zuraffa_ocr.dart](packages/zuraffa_ocr/lib/zuraffa_ocr.dart#L9-L13)

## How the Pieces Fit Together

Before reading the diagram, hold three facts in mind: the **app** talks only to `OcrService`; the **service** owns a registry of compiled modules and delegates to an `OcrPort`; the **adapter** implements that port and funnels every call through the shared `PlatformOcrEnvelope`, which finally invokes the **injected channel** into native code. Arrows point in the direction of delegation — each layer knows only the layer directly beneath it.

```mermaid
flowchart TD
    App["Your app / Flutter code"] --> Service["OcrService\n(module registry + lifecycle guards)"]
    Service --> Port["OcrPort\n(abstract, pure Dart)"]
    Port -.implemented by.-> Adapter["Platform adapter\n(Android / iOS / macOS)"]
    Adapter --> Envelope["PlatformOcrEnvelope\n(timeout, validation, error mapping)"]
    Envelope --> Channel["Injected ChannelInvoke\n(supplied by the app)"]
    Channel --> Native["Native OCR engine"]
    Adapter -.typed failure.-> Exception["Adapter-typed exception\n(code, message, recoverable)"]
    Service -.typed failure.-> Exception
```

The value of this shape is **substitution**: because the transport is injected, you can swap a real channel for a fake one in tests, and because the port is abstract, you can swap a recording port for a real adapter without touching the service. The envelope is the single choke point where timeouts, payload validation, and error-to-exception mapping happen, so every adapter inherits identical behaviour for free.

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L13-L53), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L34-L92)

## The Typed Contract at a Glance

The whole public surface of the app-facing package is small enough to memorise. The `OcrPort` declares four operations; the `OcrService` wraps them with lifecycle guards; values crossing the boundary are a sealed family of four numeric types; and every failure is a single `OcrException` carrying a `code`, a `message`, and a `recoverable` flag.

| `OcrPort` operation | Purpose |
| --- | --- |
| `isSupported()` | Whether the host platform can run WebAssembly at all |
| `compile({id, bytes})` | Compiles bytes and binds the result to an id |
| `invoke({id, export, args})` | Invokes an export on a compiled module, returning typed values |
| `unload({id})` | Releases a compiled module |

Sources: [ocr_port.dart](packages/zuraffa_ocr/lib/src/ocr_port.dart#L9-L30)

| Value type | Dart carrier | Encoded on the channel as |
| --- | --- | --- |
| `OcrI32` | `int` | `int` |
| `OcrI64` | `BigInt` | decimal `String` (lossless) |
| `OcrF32` | `double` | `double` |
| `OcrF64` | `double` | `double` |

Sources: [ocr_value.dart](packages/zuraffa_ocr/lib/src/ocr_value.dart#L7-L63)

The failure type is uniform across the whole stack: `OcrException(code, message, {recoverable})`. The `recoverable` flag is the signal a caller uses to decide whether retrying is worthwhile, and the same three-field shape is mirrored by each adapter's own exception type so a native failure never loses its structure as it crosses the boundary.

Sources: [ocr_exception.dart](packages/zuraffa_ocr/lib/src/ocr_exception.dart#L2-L16), [android_ocr_exception.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_exception.dart#L2-L16)

## Design Principles Worth Internalising

Three principles explain almost every design decision you will encounter. First, **the core is pure Dart and transport-agnostic** — the port and service import nothing platform-specific, which is what makes offline testing possible. Second, **failures are typed, never null** — when no port or channel is wired, the stack surfaces a typed `port_not_wired` or `channel_not_wired` failure instead of dereferencing null at resolve time. Third, **versions move as one** — all five packages share a mono-version and publish in dependency order, so there is never a mixed-version graph to reason about.

Sources: [ocr_port.dart](packages/zuraffa_ocr/lib/src/ocr_port.dart#L6-L13), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L66-L120), [pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L1-L12)

A note on the example folder: the snippet in `packages/zuraffa_ocr/example/README.md` shows an aspirational `ZuraffaOcr.recognizeText(...)` helper. The **verifiable, shipped API** is the port-and-service model documented above — always trust the `lib/src` sources over the example README when the two disagree.

Sources: [example/README.md](packages/zuraffa_ocr/example/README.md#L1-L26), [zuraffa_ocr.dart](packages/zuraffa_ocr/lib/zuraffa_ocr.dart#L9-L13)

## Where to Go Next

Follow this progression to move from orientation to competence. Start by getting a build on your machine, then confirm the layout, then wire an adapter, and only then descend into the contracts.

1. [Quick Start: From Clone to First Compiled Module](2-quick-start-from-clone-to-first-compiled-module) — clone, resolve, and compile your first module.
2. [Repository Layout and the Five-Package Split](3-repository-layout-and-the-five-package-split) — a closer look at how the packages depend on one another.
3. [Installing the Package and Wiring a Platform Adapter](4-installing-the-package-and-wiring-a-platform-adapter) — inject a real channel for your platform.
4. [The Ocr Port Contract and the Compile-Invoke-Unload Lifecycle](6-the-ocr-port-contract-and-the-compile-invoke-unload-lifecycle) — the full lifecycle, in depth.
5. [Ocr Service Facade: Module Registry, Lifecycle Guards, and DI Registration](7-ocr-service-facade-module-registry-lifecycle-guards-and-di-registration) — how the service guards and registers the stack.
6. [Typed Failure Taxonomy and the Recoverable Flag](9-typed-failure-taxonomy-and-the-recoverable-flag) — every failure code and what `recoverable` means for retries.