This page is your map of the `zuraffa_ocr` monorepo. Before you read any code, you need to know **where** code lives and **why** the project is split into five separate Dart packages instead of one. By the end you will understand the folder layout, the dependency direction between packages, and the single rule that explains the whole design: each package owns exactly one architectural layer.

Sources: [README.md](README.md#L14-L35)

## The Big Picture: One Repo, Five Packages

`zuraffa_ocr` is a **monorepo** — a single Git repository that holds five independently publishable Dart packages under the `packages/` directory. The root `README.md` states the mission plainly: typed OCR support built from a pure-Dart port, a recognition lifecycle, and typed failures behind an injected platform channel with federated adapters. That sentence is the seed of the five-package split, because each clause maps to a package.

Sources: [README.md](README.md#L14-L29)

The following diagram shows the five packages and the direction they depend on each other. Read it top-to-bottom: arrows point from a package to the packages it is allowed to import. A package may never import a package above it, which is what keeps the layers clean.

```mermaid
graph TD
    subgraph L4["Platform Adapters (federated siblings)"]
        AND["zuraffa_ocr_android"]
        IOS["zuraffa_ocr_ios"]
        MAC["zuraffa_ocr_macos"]
    end
    subgraph L3["Shared Transport Core"]
        PLAT["zuraffa_ocr_platform"]
    end
    subgraph L2["App-Facing Package"]
        APP["zuraffa_ocr"]
    end
    subgraph L1["External Framework"]
        Z["zuraffa (pub.dev)"]
    end

    AND --> PLAT
    IOS --> PLAT
    MAC --> PLAT
    AND --> APP
    IOS --> APP
    MAC --> APP
    PLAT --> APP
    APP --> Z
    PLAT --> Z
    AND --> Z
    IOS --> Z
    MAC --> Z
```

The arrows encode a strict rule you can verify in every `pubspec.yaml`: the app package depends only on the external `zuraffa` framework; the platform core adds a dependency on the app package; and each adapter depends on both. No package ever depends on an adapter, so the core never knows which platforms exist.

Sources: [packages/zuraffa_ocr/pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L11-L12), [packages/zuraffa_ocr_platform/pubspec.yaml](packages/zuraffa_ocr_platform/pubspec.yaml#L11-L13), [packages/zuraffa_ocr_android/pubspec.yaml](packages/zuraffa_ocr_android/pubspec.yaml#L11-L14)

## The Five Packages at a Glance

The table below is the authoritative summary of what each package is for. Notice that all five share the **same version number** (`7.6.1`) — this is the mono-version policy described later on this page.

| Package | Layer | Depends on (in-family) | Responsibility |
| --- | --- | --- | --- |
| `zuraffa_ocr` | App-facing | none | `OcrPort`, `OcrService`, typed failures, DI registration |
| `zuraffa_ocr_platform` | Shared transport core | `zuraffa_ocr` | Channel-envelope machinery over an injected channel |
| `zuraffa_ocr_android` | Adapter | `zuraffa_ocr`, `zuraffa_ocr_platform` | Android port, channel, typed exception, registration |
| `zuraffa_ocr_ios` | Adapter | `zuraffa_ocr`, `zuraffa_ocr_platform` | iOS port, channel, typed exception, registration |
| `zuraffa_ocr_macos` | Adapter | `zuraffa_ocr`, `zuraffa_ocr_platform` | macOS port, channel, typed exception, registration |

Sources: [README.md](README.md#L21-L29), [packages/zuraffa_ocr/pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L1-L12), [packages/zuraffa_ocr_ios/pubspec.yaml](packages/zuraffa_ocr_ios/pubspec.yaml#L11-L14), [packages/zuraffa_ocr_macos/pubspec.yaml](packages/zuraffa_ocr_macos/pubspec.yaml#L11-L14)

## Why Five Packages Instead of One

The split follows a **clean-architecture** layering (the `clean-architecture` topic is declared in every `pubspec.yaml`). Each package is a ring you may depend on only from the outside in. The app package defines the contract (`OcrPort`) and the facade (`OcrService`) but contains no platform code; the platform core holds the reusable transport envelope but invents no exception types of its own; and each adapter is a thin, disposable shell that wires a real platform channel to the shared envelope.

Sources: [packages/zuraffa_ocr/pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L21-L24), [packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L10-L25)

A beginner-friendly way to hold this in your head: think of the app package as the **contract and the front desk**, the platform package as the **shared telephone wiring**, and the three adapters as **one telephone per room**. The front desk never touches a phone directly, and the wiring never decides what language a caller speaks — that is each adapter's job. The platform envelope's own documentation confirms this design: the core "never invents an exception type of its own" and delegates to the calling adapter's factory.

Sources: [packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L10-L16)

## The Uniform Package Skeleton

Every one of the five packages has an **identical internal shape**. This repetition is deliberate: once you learn the skeleton for one package, you can navigate all five. The tree below is the canonical layout, shown for `zuraffa_ocr`; the other four mirror it exactly.

```
packages/zuraffa_ocr/
├── CHANGELOG.md
├── LICENSE
├── README.md
├── analysis_options.yaml
├── example/
│   └── README.md
├── lib/
│   ├── src/                     # implementation files (private)
│   │   ├── ocr_exception.dart
│   │   ├── ocr_module.dart
│   │   ├── ocr_port.dart
│   │   ├── ocr_service.dart
│   │   └── ocr_value.dart
│   └── zuraffa_ocr.dart         # public barrel (the only import target)
├── pubspec.yaml
└── test/
    ├── ocr_service_test.dart
    └── ocr_value_test.dart
```

Sources: [packages/zuraffa_ocr](packages/zuraffa_ocr)

The key convention is the **`lib/src/` + barrel** pattern. Files inside `lib/src/` are implementation details; the single file `lib/zuraffa_ocr.dart` is the public entry point that re-exports them. Consumers import only the barrel, never the `src` files directly, which lets the internal file names change without breaking anyone.

Sources: [packages/zuraffa_ocr/lib/zuraffa_ocr.dart](packages/zuraffa_ocr/lib/zuraffa_ocr.dart#L1-L13), [packages/zuraffa_ocr_platform/lib/zuraffa_ocr_platform.dart](packages/zuraffa_ocr_platform/lib/zuraffa_ocr_platform.dart#L1-L4)

The three adapter packages share an even more specific four-file `src/` set — a registration seam, a channel, a typed exception, and a port — exported through their barrel. The Android barrel below is representative; iOS and macOS are structurally identical with the platform name swapped.

Sources: [packages/zuraffa_ocr_android/lib/zuraffa_ocr_android.dart](packages/zuraffa_ocr_android/lib/zuraffa_ocr_android.dart#L1-L8), [packages/zuraffa_ocr_ios/lib/zuraffa_ocr_ios.dart](packages/zuraffa_ocr_ios/lib/zuraffa_ocr_ios.dart#L1-L8), [packages/zuraffa_ocr_macos/lib/zuraffa_ocr_macos.dart](packages/zuraffa_ocr_macos/lib/zuraffa_ocr_macos.dart#L1-L8)

## How the Layers Connect in Code

The dependency arrows from the diagram are not theoretical — you can see them in the `import` lines. An adapter's registration file imports the app package to obtain `OcrPort`, and its channel file imports the platform package to obtain the shared envelope. This is the concrete wiring that the layering permits.

Sources: [packages/zuraffa_ocr_android/lib/src/register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L1-L6), [packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L1-L3)

The channel is where the platform package earns its keep: it constructs a `PlatformOcrEnvelope` and passes in the adapter's own exception factory and error mapper. The envelope then handles timeouts and payload validation for every adapter, so that logic is written once rather than three times.

Sources: [packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L26-L43)

## Root-Level Layout

Outside `packages/`, the repository root holds the tooling and governance that surround the five packages. The most important directories for a newcomer are `scripts/` (publish automation), `specs/` (spec-driven development records), and `.specify/` plus `.kimi-code/` (the agent workflow scaffolding).

| Path | Purpose |
| --- | --- |
| `packages/` | The five federated plugin packages |
| `scripts/` | Publish-pipeline shell scripts (`publish.sh`, `prepare_for_publish.sh`, etc.) |
| `specs/` | Spec-driven development records, one folder per feature |
| `.specify/` | Spec-kit templates, scripts, memory, and workflows |
| `.kimi-code/skills/` | Mirrored agent skills (speckit-*) |
| `AGENTS.md` | Agent rules of engagement and fleet guardrails |
| `PUBLISH.md` | Publish configuration and ordering |
| `CHANGELOG.md` / `LICENSE` / `README.md` | Root-level release notes, license, and overview |

Sources: [specs/README.md](specs/README.md#L1-L5), [PUBLISH.md](PUBLISH.md#L1-L22), [AGENTS.md](AGENTS.md#L17-L37)

The `specs/` directory is intentionally near-empty at the top level: it contains a `README.md` explaining that records live one folder per feature in `NNNN-slug/spec.md` form. This is the on-disk footprint of the spec-driven workflow covered in the Deep Dive section.

Sources: [specs/README.md](specs/README.md#L1-L5)

## The Mono-Version Rule and Publish Order

All five packages carry the **same version** (`7.6.1`) and are published together in a fixed order. The order is not alphabetical — it is dependency order, app package first, so that when a sibling runs its publish dry-run the in-family dependencies it declares already exist on pub.dev.

| Order | Package | Why this position |
| --- | --- | --- |
| 1 | `zuraffa_ocr` | No in-family dependencies; must exist first |
| 2 | `zuraffa_ocr_platform` | Depends only on the app package |
| 3 | `zuraffa_ocr_android` | Depends on app + platform core |
| 4 | `zuraffa_ocr_ios` | Depends on app + platform core |
| 5 | `zuraffa_ocr_macos` | Depends on app + platform core |

Sources: [PUBLISH.md](PUBLISH.md#L5-L15), [scripts/publish.sh](scripts/publish.sh#L9-L29)

The mono-version policy is stated explicitly in `PUBLISH.md`: every package in the zuraffa fleet shares one version number, and whenever a version is bumped the install guide in the README must be updated in the same change. This is why all five `pubspec.yaml` files read `version: 7.6.1` in lockstep.

Sources: [PUBLISH.md](PUBLISH.md#L37-L39), [packages/zuraffa_ocr/pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L5-L5)

One last layout detail worth knowing early: the root `.gitignore` excludes `pubspec.lock`. The lockfile is treated as a publish-time artifact rather than a committed file, which ties into the dependency-hygiene workflow described in the release-engineering pages.

Sources: [.gitignore](.gitignore#L1-L5)

## Where to Go Next

Now that you can navigate the five packages, follow the catalog in order to build on this map:

- [Installing the Package and Wiring a Platform Adapter](4-installing-the-package-and-wiring-a-platform-adapter) — turn the static layout into a running dependency graph in your own app.
- [Running the Suite Offline with `dart test`](5-running-the-suite-offline-with-dart-test) — see the `test/` directory of each package in action.
- [The Ocr Port Contract and the Compile-Invoke-Unload Lifecycle](6-the-ocr-port-contract-and-the-compile-invoke-unload-lifecycle) — open the app package's `ocr_port.dart` and learn the contract every adapter implements.
- [The Shared Channel Envelope: Timeouts, Payload Validation, and Error Mapping](10-the-shared-channel-envelope-timeouts-payload-validation-and-error-mapping) — go inside the platform core's `PlatformOcrEnvelope`.
- [Mono-Version Policy and the Publish Branch Pipeline](17-mono-version-policy-and-the-publish-branch-pipeline) — the full release story behind the version-lockstep you saw here.