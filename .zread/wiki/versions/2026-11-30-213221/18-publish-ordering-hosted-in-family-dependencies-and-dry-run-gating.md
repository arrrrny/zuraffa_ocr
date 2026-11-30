This page documents the mechanics that make the five-package `zuraffa_ocr` monorepo releasable as a coherent set on pub.dev: the **topological publish order** that the federated siblings force, the **hosted caret constraints** that bind the family together at publish time, and the **dry-run gate plus propagation wait** that turns a naive loop into a safe, idempotent, resumable release. It is the operational companion to the policy overview in [Mono-Version Policy and the Publish Branch Pipeline](17-mono-version-policy-and-the-publish-branch-pipeline) and the hygiene rules in [Dependency Hygiene: Lockfile Alignment and Upgrade Chores](19-dependency-hygiene-lockfile-alignment-and-upgrade-chores).

## The Publish Order Is a Topological Sort, Not a Preference

The publish sequence is not arbitrary — it is the reverse of the dependency graph. Because the federated adapters declare the app-facing package and the shared core as **hosted** dependencies, pub.dev must already hold those versions before a dependent's `--dry-run` can resolve. The canonical order is therefore fixed: `zuraffa_ocr` first, then `zuraffa_ocr_platform`, then the three adapters `zuraffa_ocr_android`, `zuraffa_ocr_ios`, `zuraffa_ocr_macos`. This ordering is declared identically in the human-facing `PUBLISH.md` and in the executable `PACKAGES_IN_ORDER` array that drives the publish loop, so the documentation and the automation cannot drift apart silently.

Sources: [PUBLISH.md](PUBLISH.md#L8-L15), [publish.sh](scripts/publish.sh#L9-L9)

```mermaid
flowchart TD
    A["zuraffa_ocr<br/>(app-facing, no in-family deps)"] --> B["zuraffa_ocr_platform<br/>deps: zuraffa_ocr ^V"]
    B --> C["zuraffa_ocr_android<br/>deps: zuraffa_ocr ^V, platform ^V"]
    B --> D["zuraffa_ocr_ios<br/>deps: zuraffa_ocr ^V, platform ^V"]
    B --> E["zuraffa_ocr_macos<br/>deps: zuraffa_ocr ^V, platform ^V"]
    A -.->|"dry-run gate"| G{"dart pub publish<br/>--dry-run"}
    G -->|"green"| H["dart pub publish --force"]
    H -->|"poll pub.dev ≤ 30×10s"| I["propagation wait"]
    I --> B
```

The diagram encodes the single hard rule: a node cannot clear its dry-run gate until every upstream node it depends on has both published **and** propagated to pub.dev. The dashed edge from the app package to the gate is the first place this bites, because every sibling transitively depends on `zuraffa_ocr`.

Sources: [publish.sh](scripts/publish.sh#L12-L29), [PUBLISH.md](PUBLISH.md#L35-L35)

## Hosted In-Family Dependencies Bind the Family at Publish Time

Every package in the family declares its siblings with **hosted caret constraints** (`^7.6.1`) rather than `path:` references. A repository-wide search confirms there are zero `path:` entries in any of the five `pubspec.yaml` files — the family is wired purely through versioned, hosted constraints. This is the deliberate design that makes the dry-run gate meaningful: a `path:` dependency would resolve locally and let a dependent "publish" against a sibling that does not yet exist on pub.dev, producing a broken release. Hosted constraints refuse to resolve until the sibling is genuinely available.

Sources: [zuraffa_ocr_platform/pubspec.yaml](packages/zuraffa_ocr_platform/pubspec.yaml#L11-L13), [zuraffa_ocr_android/pubspec.yaml](packages/zuraffa_ocr_android/pubspec.yaml#L11-L14), [zuraffa_ocr_ios/pubspec.yaml](packages/zuraffa_ocr_ios/pubspec.yaml#L11-L14), [zuraffa_ocr_macos/pubspec.yaml](packages/zuraffa_ocr_macos/pubspec.yaml#L11-L14)

| Package | Role | In-family hosted dependencies |
| --- | --- | --- |
| `zuraffa_ocr` | App-facing port, service, failures, DI | none (only `zuraffa: ^7.6.1`) |
| `zuraffa_ocr_platform` | Shared channel-envelope core | `zuraffa_ocr: ^7.6.1` |
| `zuraffa_ocr_android` | Android adapter | `zuraffa_ocr: ^7.6.1`, `zuraffa_ocr_platform: ^7.6.1` |
| `zuraffa_ocr_ios` | iOS adapter | `zuraffa_ocr: ^7.6.1`, `zuraffa_ocr_platform: ^7.6.1` |
| `zuraffa_ocr_macos` | macOS adapter | `zuraffa_ocr: ^7.6.1`, `zuraffa_ocr_platform: ^7.6.1` |

Sources: [zuraffa_ocr/pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L11-L12), [zuraffa_ocr_platform/pubspec.yaml](packages/zuraffa_ocr_platform/pubspec.yaml#L11-L13), [zuraffa_ocr_android/pubspec.yaml](packages/zuraffa_ocr_android/pubspec.yaml#L11-L14), [zuraffa_ocr_ios/pubspec.yaml](packages/zuraffa_ocr_ios/pubspec.yaml#L11-L14), [zuraffa_ocr_macos/pubspec.yaml](packages/zuraffa_ocr_macos/pubspec.yaml#L11-L14)

The caret constraint is not decorative — it is the mono-version contract in machine-readable form. Because every package shares one version number, a `^7.6.1` on a sibling is simultaneously a floor and a ceiling that matches the family's current release. When `prepare_for_publish.sh` bumps the version, it rewrites these constraints in lockstep so the graph stays internally consistent for the release being cut.

Sources: [PUBLISH.md](PUBLISH.md#L39-L39), [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L26-L35)

## Dry-Run Gating Turns Publishing Into a Verified, Ordered Build

The publish loop is where the ordering, the hosted constraints, and the gating converge. For each package the script performs four steps in strict sequence: read the version from the package's `pubspec.yaml`, skip if that version already exists on pub.dev, run `dart pub publish --dry-run`, and only on a green dry-run run `dart pub publish --force`. Any non-zero exit from either command aborts the entire release with `set -e` semantics plus an explicit `exit 1`, so a failure in an early package halts the run before any dependent is attempted.

Sources: [publish.sh](scripts/publish.sh#L12-L22)

The gate exists precisely because of the hosted constraints described above. As `PUBLISH.md` states plainly, sibling packages **fail** `dart pub publish --dry-run` until their hosted in-family dependencies exist on pub.dev; publishing in order makes each dry-run go green in turn. The dry-run is therefore not a formality — it is the mechanism that proves the dependency graph is satisfiable against the live registry at the moment of release.

Sources: [PUBLISH.md](PUBLISH.md#L35-L35), [publish.sh](scripts/publish.sh#L21-L22)

The final piece is the **propagation wait**. Immediately after a successful `--force`, the loop polls `https://pub.dev/api/packages/<pkg>` up to 30 times with a 10-second sleep between attempts (≈5 minutes ceiling) until the just-published version appears in the registry index. Only then does the loop advance to the next, dependent package. This closes the race between "published" and "resolvable," which is the practical reason a dependent's dry-run would otherwise fail even after a correct publish.

Sources: [publish.sh](scripts/publish.sh#L24-L29)

| Loop phase | Command / check | Failure behavior |
| --- | --- | --- |
| Version read | `grep "^version:" pubspec.yaml` | empty version aborts (set -e) |
| Idempotency skip | `curl pub.dev/api/packages/<pkg>` contains version | skip package, continue |
| Dry-run gate | `dart pub publish --dry-run` | print `Dry-run failed`, `exit 1` |
| Publish | `dart pub publish --force` | print `Publish failed`, `exit 1` |
| Propagation | poll registry ≤ 30×10s | proceed after version visible |

Sources: [publish.sh](scripts/publish.sh#L13-L29)

## Version Alignment Happens Before the Gate, in `prepare_for_publish`

The dry-run gate can only pass if the versions and constraints are already aligned, and that alignment is the job of `prepare_for_publish.sh`. The script validates that the supplied version is strict `X.Y.Z` semver, creates a `publish-<version>` branch, then iterates the same five packages rewriting both the `version:` line and every in-family `zuraffa_ocr:` / `zuraffa_ocr_platform:` caret constraint to `^<version>`. It uses the `-i.bak` in-place form of `sed` because that is the one form both BSD (macOS) and GNU sed accept — a portability detail that matters on the `darwin` host this repo is developed on.

Sources: [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L8-L35)

The same script propagates the root `CHANGELOG.md` entry for the version into each package's `CHANGELOG.md`, so the release notes are consistent across the family before anything is published. It then commits everything on the publish branch, leaving the tree in exactly the state the dry-run gate will validate.

Sources: [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L37-L57), [zuraffa_ocr_android/CHANGELOG.md](packages/zuraffa_ocr_android/CHANGELOG.md#L1-L3)

## Overrides Are Dev-Only and Never Need Restoring

Each package carries a `dependency_overrides` block pinning `xml: 7.1.0` to keep transitive graphs resolving cleanly, but this never complicates publishing. As `PUBLISH.md` and `restore_dev_setup.sh` both state, **pub ignores `dependency_overrides` when publishing** — the overrides are stripped from the published archive automatically. Consequently there is no path-to-versioned conversion to reverse after a release, and the restore step is a deliberate no-op that simply prints an explanation.

Sources: [zuraffa_ocr/pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L26-L29), [PUBLISH.md](PUBLISH.md#L22-L22), [restore_dev_setup.sh](scripts/restore_dev_setup.sh#L1-L8)

This is the property that lets the repo "publish straight from its committed state": the committed `pubspec.yaml` files are simultaneously valid for local development (with overrides) and for publication (overrides ignored), so no pre-publish rewrite and no post-publish restore are required.

Sources: [restore_dev_setup.sh](scripts/restore_dev_setup.sh#L3-L7), [PUBLISH.md](PUBLISH.md#L34-L34)

## Closing the Release: Merge, Tag, and Delete

Once every package is published and propagated, `push_to_master.sh -f` finalizes the release. It locates the `publish-*` branch, derives the version from the branch name, merges it into `master` with `--no-ff`, tags the merge with the version, pushes master and tags, and — under `-f` — deletes the local and remote publish branches. This is the post-publish step in the documented workflow, and it is what turns the ephemeral publish branch into a permanent, tagged point in history.

Sources: [PUBLISH.md](PUBLISH.md#L17-L21), [push_to_master.sh](scripts/push_to_master.sh#L6-L24)

The full release therefore reads as a five-stage pipeline: write the root `CHANGELOG.md` entry, run `prepare_for_publish.sh <version>`, push the publish branch, run `publish.sh` (allowing 10–30 minutes for the propagation waits), and finish with `push_to_master.sh -f`. Each stage's output is the next stage's precondition, and the dry-run gate sits at the center as the checkpoint that guarantees the family is internally consistent before anything reaches the public registry.

Sources: [PUBLISH.md](PUBLISH.md#L24-L30), [publish.sh](scripts/publish.sh#L24-L29)

## Where to Go Next

The publish mechanics here are only half of release hygiene — the lockfile alignment and `dart pub outdated` chore obligations that must accompany any release are covered in [Dependency Hygiene: Lockfile Alignment and Upgrade Chores](19-dependency-hygiene-lockfile-alignment-and-upgrade-chores). For the policy layer that governs why the whole family shares one version and how the publish branch is structured, return to [Mono-Version Policy and the Publish Branch Pipeline](17-mono-version-policy-and-the-publish-branch-pipeline). To understand what the published adapters actually contain, see [Adapter Anatomy: Channel, Port, Exception, and Registration Seams](11-adapter-anatomy-channel-port-exception-and-registration-seams).