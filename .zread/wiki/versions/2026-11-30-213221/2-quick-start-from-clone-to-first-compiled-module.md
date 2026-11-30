This page takes you from a fresh clone of `zuraffa_ocr` to a green test suite and your **first compiled module** — the moment `OcrService.compile` binds a byte payload to an id and hands you back an `OcrModule` you can invoke and unload. The path is deliberately **offline**: the whole recognition lifecycle runs against an in-memory port with no simulator, no native shell, and no device, because the transport is injected behind a platform-neutral contract. By the end you will have run the actual test harness that ships in the repo, seen the typed failure taxonomy fire on real lifecycle mistakes, and understood where the five federated packages fit. This page is scoped to setup and the first compile only; the deeper mechanics live in the pages linked under [Orientation](#orientation) and [Deep Dive](#deep-dive).

Sources: [zuraffa_ocr.dart](packages/zuraffa_ocr/lib/zuraffa_ocr.dart#L1-L14) [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L10-L64)

## What "First Compiled Module" Means Here

In this codebase a **module** is not a Dart library — it is a compiled WebAssembly unit that the OCR engine holds under a string id until you release it. The `OcrPort` contract defines exactly four operations: `isSupported`, `compile`, `invoke`, and `unload`, and the `OcrService` facade wraps them with a registry that enforces the **compile → invoke → unload** lifecycle. Your "first compiled module" is therefore the sequence where you call `compile(id: ..., bytes: ...)`, receive an `OcrModule` carrying the bound `id` and `byteLength`, invoke an export on it, and then unload it — all without touching real hardware, because a fake port stands in for the platform.

Sources: [ocr_port.dart](packages/zuraffa_ocr/lib/src/ocr_port.dart#L6-L30) [ocr_module.dart](packages/zuraffa_ocr/lib/src/ocr_module.dart#L1-L8)

The diagram below shows the end-to-end path this page walks, from clone to a verified first compile.

```mermaid
flowchart TD
    A[Clone repo] --> B[Install Dart SDK ^3.11.0]
    B --> C[cd packages/zuraffa_ocr]
    C --> D[dart pub get]
    D --> E[dart test -j 2]
    E --> F{Suite green?}
    F -- no --> G[Read Troubleshooting]
    G --> D
    F -- yes --> H[First compiled module]
    H --> I[compile -> invoke -> unload]
    I --> J[Explore Orientation pages]
```

## Prerequisites

The monorepo is pure Dart — there is no Flutter SDK requirement for the packages themselves, only the Dart SDK pinned at `^3.11.0` in every `pubspec.yaml`. You need `dart` on your `PATH` and a network connection for the one-time dependency resolution; after that the test suite runs fully offline.

| Requirement | Value | Where it is declared |
| --- | --- | --- |
| Dart SDK | `^3.11.0` | every package `pubspec.yaml` `environment.sdk` |
| Test runner | `package:test ^1.25.0` | `dev_dependencies` |
| Lints | `package:lints ^4.0.0` | `dev_dependencies` + `analysis_options.yaml` |
| Framework dep | `zuraffa ^7.6.1` (re-exports `GetIt`) | `dependencies` |
| Network | needed once for `dart pub get` | — |

Sources: [pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L8-L19) [analysis_options.yaml](packages/zuraffa_ocr/analysis_options.yaml#L1-L2)

## Step 1 — Clone and Enter the App Package

Clone the repository, then move into the app-facing package `packages/zuraffa_ocr`. This is the package you compile first because it owns the port contract, the service facade, the typed failures, and the value encoding — everything the other four packages build on top of.

```bash
git clone https://github.com/arrrrny/zuraffa_ocr.git
cd zuraffa_ocr/packages/zuraffa_ocr
```

Sources: [README.md](README.md#L21-L37) [pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L1-L18)

## Step 2 — Resolve Dependencies

Run `dart pub get` inside the package. This resolves `zuraffa`, `test`, and `lints` and writes a `pubspec.lock`. Note that `pubspec.lock` is git-ignored, so every fresh clone resolves its own lockfile — the resolved versions are what your first compile actually runs against.

```bash
dart pub get
```

Sources: [pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L11-L16) [gitignore](.gitignore#L1-L6)

## Step 3 — Run the Suite Offline (Your First Green Build)

Run the tests with the concurrency cap the fleet mandates. The cap of **2** is a hard guardrail — an un-capped fan once starved the shared host — and there is no config-file knob for it, so the flag must be passed every time.

```bash
dart test -j 2
```

When this prints a green suite you have confirmed the toolchain, the dependency graph, and the offline transport seam all work together. The suite exercises the exact lifecycle you are about to reproduce by hand: it compiles a module, invokes an export through a recording port, and asserts the typed failures for calling before compiling, double-compiling, and resolving without a wired port.

Sources: [AGENTS.md](AGENTS.md#L153-L173) [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L42-L132)

## Step 4 — Compile Your First Module

The shortest path to a compiled module is the same one the test harness uses: a **recording port** implements `OcrPort` in memory, and `OcrService` drives the lifecycle over it. The snippet below is the minimal, self-contained version of that harness — it compiles a three-byte module, invokes its `run` export, and unloads it.

```dart
import 'dart:typed_data';
import 'package:zuraffa_ocr/zuraffa_ocr.dart';

// A pure-Dart port: no channel, no device — it records calls and
// returns a real OcrModule bound to the requested id.
class RecordingPort implements OcrPort {
  @override
  Future<bool> isSupported() async => true;

  @override
  Future<OcrModule> compile({required String id, required Uint8List bytes}) async =>
      OcrModule(id: id, byteLength: bytes.lengthInBytes);

  @override
  Future<List<OcrValue>> invoke({
    required String id,
    required String export,
    List<OcrValue> args = const [],
  }) async =>
      [const OcrI32(42)];

  @override
  Future<void> unload({required String id}) async {}
}

Future<void> main() async {
  final service = OcrService(port: RecordingPort());

  final module = await service.compile(
    id: 'demo',
    bytes: Uint8List.fromList([1, 2, 3]),
  ); // -> OcrModule(id: 'demo', byteLength: 3)

  final results = await service.call(id: 'demo', export: 'run', args: const [OcrI32(1)]);
  print(results.single); // OcrI32(42)

  await service.unload(id: 'demo'); // module released, further calls fail typed
}
```

The `compile` call returns an `OcrModule` whose `byteLength` mirrors the input, and `service.compiledModules` now contains `'demo'`. The `call` routes through the port's `invoke` and returns typed `OcrValue`s — here a single `OcrI32(42)`. The `unload` releases the module so any later call surfaces the typed `not_compiled` failure rather than a null dereference.

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L8-L71) [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L24-L63)

The sequence below traces what happens inside that snippet, from the facade down to the port.

```mermaid
sequenceDiagram
    participant You
    participant Service as OcrService
    participant Port as OcrPort (Recording)
    You->>Service: compile(id, bytes)
    Service->>Service: guard: already_compiled?
    Service->>Port: compile(id, bytes)
    Port-->>Service: OcrModule(id, byteLength)
    Service-->>You: OcrModule
    You->>Service: call(id, export, args)
    Service->>Service: guard: not_compiled?
    Service->>Port: invoke(id, export, args)
    Port-->>Service: [OcrI32(42)]
    Service-->>You: List<OcrValue>
    You->>Service: unload(id)
    Service->>Port: unload(id)
    Service->>Service: drop from registry
```

## Step 5 — See the Typed Failures Fire

The lifecycle guards are the reason the facade exists. If you skip `compile` and call straight away, or compile the same id twice, the service throws a typed `OcrException` **before** the port is reached. The suite asserts both, and you can reproduce them by removing the `compile` line above — `call` then throws `not_compiled`, and a second `compile('demo', ...)` throws `already_compiled`, both with `recoverable: false`.

| Mistake | Failure code | Recoverable | Raised by |
| --- | --- | --- | --- |
| Call before compile | `not_compiled` | `false` | `OcrService._requireCompiled` |
| Compile same id twice | `already_compiled` | `false` | `OcrService.compile` |
| Resolve with no port wired | `port_not_wired` | `false` | `_UnwiredOcrPort` |
| Decode a non-scalar payload | `malformed_value` | `false` | `OcrValue.decode` |

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L28-L98) [ocr_value.dart](packages/zuraffa_ocr/lib/src/ocr_value.dart#L22-L34) [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L73-L123)

## Step 6 — Verify with the Analyzer

Before moving on, run the static analyzer to confirm the package is lint-clean under `package:lints/recommended.yaml`. A clean analyze plus a green suite is the definition of "done" for this page.

```bash
dart analyze
```

Sources: [analysis_options.yaml](packages/zuraffa_ocr/analysis_options.yaml#L1-L2)

## Troubleshooting

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| `dart: command not found` | SDK not on `PATH` | Install Dart `^3.11.0`, reopen the shell |
| Resolution picks an unexpected version | fresh clone, no committed lockfile | expected — `pubspec.lock` is git-ignored; re-run `dart pub get` |
| `port_not_wired` at runtime | resolved `OcrService` with no adapter | pass a port to `registerOcrDependencies`, or use `OcrService(port: ...)` directly |
| `channel_not_wired` on a device | adapter registered without a channel | inject a channel into `registerIosOcrDependencies` / `registerAndroidOcrDependencies` |
| Tests starve the host | concurrency left un-capped | always pass `-j 2` (`dart test -j 2`) |
| `xml` version conflict | transitive `minio` pulls `xml 6.x` | the `dependency_overrides: xml: 7.1.0` pin already handles it |

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L66-L120) [register.dart](packages/zuraffa_ocr_ios/lib/src/register.dart#L8-L35) [pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L26-L29) [AGENTS.md](AGENTS.md#L153-L173)

## Orientation

Now that the toolchain is green and you have compiled a module, the following pages build the mental model around what you just ran. Read them in this order:

- [Repository Layout and the Five-Package Split](3-repository-layout-and-the-five-package-split) — why the monorepo is split into an app package, a platform core, and three federated adapters.
- [Installing the Package and Wiring a Platform Adapter](4-installing-the-package-and-wiring-a-platform-adapter) — swap the recording port for a real `registerIosOcrDependencies` / `registerAndroidOcrDependencies` call.
- [Running the Suite Offline with `dart test`](5-running-the-suite-offline-with-dart-test) — the full offline testing story, including the concurrency cap and fake channels.

## Deep Dive

When you want the contracts behind the compile you just performed:

- [The Ocr Port Contract and the Compile-Invoke-Unload Lifecycle](6-the-ocr-port-contract-and-the-compile-invoke-unload-lifecycle) — the four-operation contract in full.
- [Ocr Service Facade: Module Registry, Lifecycle Guards, and DI Registration](7-ocr-service-facade-module-registry-lifecycle-guards-and-di-registration) — the registry and guard logic you exercised above.
- [Value Encoding Across the Channel Boundary (i32/i64/f32/f64)](8-value-encoding-across-the-channel-boundary-i32-i64-f32-f64) — how `OcrValue` travels over the channel.
- [Typed Failure Taxonomy and the Recoverable Flag](9-typed-failure-taxonomy-and-the-recoverable-flag) — the full failure taxonomy behind the table above.