Every package in this repository ships under a single shared version number, and every release travels through a dedicated `publish-<version>` branch that is prepared, published, and merged by four small shell scripts. This page explains the **mono-version contract** that binds the five federated packages together, the **branch lifecycle** that isolates a release from `master`, and the exact invariants each stage enforces. It is the conceptual and procedural foundation for the more mechanical concerns of [Publish Ordering, Hosted In-Family Dependencies, and Dry-Run Gating](18-publish-ordering-hosted-in-family-dependencies-and-dry-run-gating) and [Dependency Hygiene: Lockfile Alignment and Upgrade Chores](19-dependency-hygiene-lockfile-alignment-and-upgrade-chores).

## The Mono-Version Contract

The governing rule is stated once, at the foot of the publish configuration: **every package in the zuraffa fleet shares one version number**, and a fleet-wide bump is driven from the sibling `zuraffa` repository rather than from inside this one. The current release is `7.6.1`, and all five packages declare exactly that version in their manifests — there is no per-package drift, no independent adapter versioning, and no "the platform package is a patch behind" situation. When a version is updated, the install guide in this repository's `README.md` **must** be moved to the same release version in the same change, so the documented install line and the published artifact never disagree.

Sources: [PUBLISH.md](PUBLISH.md#L39-L40)

The table below is the concrete realization of that contract as it stands in the tree. Each row is a package, and the version column is identical across all five because the mono-version policy forbids divergence.

| Package | Role | Version | In-family hosted dependencies |
| --- | --- | --- | --- |
| `zuraffa_ocr` | App-facing facade | `7.6.1` | `zuraffa ^7.6.1` |
| `zuraffa_ocr_platform` | Shared channel-envelope core | `7.6.1` | `zuraffa ^7.6.1`, `zuraffa_ocr ^7.6.1` |
| `zuraffa_ocr_android` | Android adapter | `7.6.1` | `zuraffa ^7.6.1`, `zuraffa_ocr ^7.6.1`, `zuraffa_ocr_platform ^7.6.1` |
| `zuraffa_ocr_ios` | iOS adapter | `7.6.1` | `zuraffa ^7.6.1`, `zuraffa_ocr ^7.6.1`, `zuraffa_ocr_platform ^7.6.1` |
| `zuraffa_ocr_macos` | macOS adapter | `7.6.1` | `zuraffa ^7.6.1`, `zuraffa_ocr ^7.6.1`, `zuraffa_ocr_platform ^7.6.1` |

Sources: [zuraffa_ocr/pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L5-L13), [zuraffa_ocr_platform/pubspec.yaml](packages/zuraffa_ocr_platform/pubspec.yaml#L5-L14), [zuraffa_ocr_android/pubspec.yaml](packages/zuraffa_ocr_android/pubspec.yaml#L5-L15), [zuraffa_ocr_ios/pubspec.yaml](packages/zuraffa_ocr_ios/pubspec.yaml#L5-L15), [zuraffa_ocr_macos/pubspec.yaml](packages/zuraffa_ocr_macos/pubspec.yaml#L5-L15)

## Why One Version: In-Family Hosted Dependencies

The mono-version policy is not arbitrary bookkeeping — it is what makes the federated graph resolvable on `pub.dev`. The adapters declare the app package and the platform core as **hosted** dependencies with caret constraints pinned to the shared version, so a consumer who installs `zuraffa_ocr_android 7.6.1` transitively pulls `zuraffa_ocr 7.6.1` and `zuraffa_ocr_platform 7.6.1` from the registry. If the versions could drift, those caret constraints would resolve to mismatched artifacts and the envelope contract shared across the boundary would break.

The diagram below shows the dependency direction. Read it top-down: the app package sits at the root, the platform core sits beneath it, and the three platform adapters sit at the leaves, each depending on everything above it. Every edge is a hosted `^7.6.1` constraint.

```mermaid
graph TD
    A["zuraffa_ocr 7.6.1"] --> Z["zuraffa ^7.6.1"]
    P["zuraffa_ocr_platform 7.6.1"] --> A
    P --> Z
    AND["zuraffa_ocr_android 7.6.1"] --> P
    AND --> A
    IOS["zuraffa_ocr_ios 7.6.1"] --> P
    IOS --> A
    MAC["zuraffa_ocr_macos 7.6.1"] --> P
    MAC --> A
```

Sources: [zuraffa_ocr/pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L11-L13), [zuraffa_ocr_platform/pubspec.yaml](packages/zuraffa_ocr_platform/pubspec.yaml#L11-L14), [zuraffa_ocr_android/pubspec.yaml](packages/zuraffa_ocr_android/pubspec.yaml#L11-L15)

A second consequence of publishing hosted artifacts is that **local path overrides are never committed**. The `dependency_overrides` block in every manifest pins only `xml: 7.1.0` — a fleet-wide transitive pin — and the sibling `zuraffa` path override that once lived there was deliberately stripped. This matters because `pub` ignores `dependency_overrides` entirely when it builds the publish archive, so a `zikzak`-style sibling path override never needs converting back and forth; the committed state is already the publishable state.

Sources: [zuraffa_ocr/pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L26-L29), [restore_dev_setup.sh](scripts/restore_dev_setup.sh#L3-L7)

## The Publish Branch Lifecycle

A release never happens on `master`. It happens on a throwaway `publish-<version>` branch that is created from a clean working tree, carries the version bump and changelog propagation as a single commit, is published from, and is then merged back with `--no-ff` and deleted. The four scripts map one-to-one onto the four stages, and the operator drives them in sequence.

The flowchart below is the whole pipeline. Each node is a script invocation; the diamond is the guard the prepare stage enforces before any branch is created. Follow the arrows left to right — the branch is born, published, and retired in that order.

```mermaid
flowchart LR
    A["Write ## version<br/>at top of root CHANGELOG"] --> B["prepare_for_publish.sh<br/>create publish-version branch<br/>bump versions + constraints<br/>propagate CHANGELOG + commit"]
    B --> C["git push origin<br/>publish-version"]
    C --> D["publish.sh<br/>dry-run + publish per package<br/>wait for propagation"]
    D --> E["push_to_master.sh -f<br/>merge --no-ff, tag, push<br/>delete branch"]
    B -. "dirty tree / bad semver" .-> X["abort"]
```

Sources: [PUBLISH.md](PUBLISH.md#L17-L30)

### Stage 1 — `prepare_for_publish.sh`: Branch Birth and Version Bump

The prepare stage is the only stage that mutates files, and it is deliberately defensive. It first resolves the target version — either from the argument or by reading the app package's current `version:` line — and rejects anything that is not strict `X.Y.Z` semver. It then refuses to proceed on a dirty working tree and refuses to reuse an already-existing `publish-<version>` branch, so a half-finished release can never be silently overwritten.

Sources: [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L8-L24)

Once the branch exists, the script walks the same five-package list used everywhere else and, for each manifest, rewrites the `version:` line to the target and rewrites any in-family `zuraffa_ocr:` / `zuraffa_ocr_platform:` constraint to `^<version>`. The in-place edit uses the `-i.bak` form because that is the only in-place syntax both BSD (macOS) and GNU `sed` accept — a bare `-i ''` is macOS-only and kills GNU `sed`. The final act is to propagate the release notes: an `awk` pass extracts the `## <version>` entry from the root `CHANGELOG.md` and prepends it to each package `CHANGELOG.md`, skipping any package that already carries the entry and falling back to the last commit subject when the root entry is missing. Everything is then staged and committed as a single `Prepare for publishing version <version>` commit.

Sources: [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L26-L57)

### Stage 2 — `publish.sh`: Ordered Publish with Propagation Gating

The publish stage is a thin, idempotent loop over the fixed package order. For each package it reads the current version, checks `pub.dev` to skip any version already present, then runs `dart pub publish --dry-run` followed by `dart pub publish --force`. After a successful publish it polls the registry API up to thirty times at ten-second intervals, blocking until the new version is visible before moving to the next package. That wait is the mechanical reason the app package publishes first — the full ordering rationale and the dry-run gating behavior are dissected in [Publish Ordering, Hosted In-Family Dependencies, and Dry-Run Gating](18-publish-ordering-hosted-in-family-dependencies-and-dry-run-gating).

Sources: [publish.sh](scripts/publish.sh#L9-L30)

### Stage 3 — `push_to_master.sh`: Merge, Tag, and Retire

The final stage locates the single `publish-*` branch, derives the version from its name, and — unless `-f` is passed — asks for confirmation. It verifies the branch actually has commits beyond `master` before doing anything, then checks out `master`, merges with `--no-ff` so the release is a distinct merge commit, tags the merge with the bare version, and pushes `master` with tags. With `-f` it also deletes the local branch and its remote counterpart, leaving no publish branch behind.

Sources: [push_to_master.sh](scripts/push_to_master.sh#L7-L24)

### The Restore Stage That Isn't

The pipeline includes a `restore_dev_setup.sh` for symmetry with other fleet repos, but here it is a deliberate no-op. Because in-family dependencies are hosted constraints and `pub` strips `dependency_overrides` from the published archive, there is nothing to convert back to a development layout after publishing — the repository publishes straight from its committed state.

Sources: [restore_dev_setup.sh](scripts/restore_dev_setup.sh#L1-L8)

## The Operator Runbook

The five-step sequence below is the canonical release procedure. The only non-script step is the first: writing the human-authored release notes at the top of the root changelog, which the prepare stage then fans out into every package.

| Step | Command | Stage | What it guarantees |
| --- | --- | --- | --- |
| 1 | Edit root `CHANGELOG.md` — add `## <version>` at top | Manual | Release notes exist before propagation |
| 2 | `./scripts/prepare_for_publish.sh <version>` | Prepare | Clean-tree + semver guards; branch born; versions/constraints bumped; changelogs propagated; committed |
| 3 | `git push origin publish-<version>` | Prepare | Branch is on the remote |
| 4 | `bash scripts/publish.sh` | Publish | Per-package dry-run gate; ordered publish; propagation waits (allow 10–30 min) |
| 5 | `bash scripts/push_to_master.sh -f` | Merge | `--no-ff` merge to `master`, version tag, push, branch deleted |

Sources: [PUBLISH.md](PUBLISH.md#L24-L30)

## Invariants and Guardrails

The pipeline's safety is a product of a small set of hard invariants. Each is enforced by a specific line of a specific script, and together they make a botched release structurally difficult.

| Invariant | Enforced by | Failure mode it prevents |
| --- | --- | --- |
| Version is strict `X.Y.Z` semver | `prepare_for_publish.sh` regex check | Tag/format drift, non-parseable versions |
| Working tree is clean before branching | `prepare_for_publish.sh` `git diff --quiet` | Unrelated edits leaking into the release commit |
| Publish branch does not already exist | `prepare_for_publish.sh` `checkout -b` guard | Overwriting a half-finished release |
| All five packages share one version | `prepare_for_publish.sh` version loop + mono-version policy | Adapter/core version skew breaking hosted constraints |
| Already-published versions are skipped | `publish.sh` registry check | Re-publish errors, wasted dry-runs |
| Dependents wait for registry propagation | `publish.sh` 30×10s poll | A dependent publishing before its dependency is visible |
| Merge only happens with real commits | `push_to_master.sh` `rev-list` guard | Empty merge / pointless tag |
| Publish branch is retired after merge | `push_to_master.sh -f` delete | Stray branches accumulating on the remote |

Sources: [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L15-L23), [publish.sh](scripts/publish.sh#L16-L28), [push_to_master.sh](scripts/push_to_master.sh#L15-L23)

## Where to Go Next

With the mono-version contract and branch lifecycle established, the natural next readings are the two pages that zoom into the mechanics this page deliberately kept at altitude: [Publish Ordering, Hosted In-Family Dependencies, and Dry-Run Gating](18-publish-ordering-hosted-in-family-dependencies-and-dry-run-gating) for why the app package leads the publish order and how each dry-run turns green in turn, and [Dependency Hygiene: Lockfile Alignment and Upgrade Chores](19-dependency-hygiene-lockfile-alignment-and-upgrade-chores) for the lockfile-alignment and `pub outdated` chore obligations that precede any release. For the broader collaboration rules that surround a release — the forklift review pool and the `/tmp`-clone work isolation — see [Agent Rules of Engagement and the Misfire Protocol](20-agent-rules-of-engagement-and-the-misfire-protocol) and [Work Isolation in Ephemeral Clones and Test Concurrency Caps](22-work-isolation-in-ephemeral-clones-and-test-concurrency-caps).