Dependency hygiene in `zuraffa_ocr` is not an afterthought bolted onto the release pipeline — it is a **fleet-level invariant** enforced by a hard rule in `AGENTS.md`, operationalized by the publish scripts, and tracked through a dedicated Spec Kit chore workflow. The core insight is deceptively simple: **the lockfile is what ships, not the declared constraint**. A `pubspec.yaml` that says `^7.3.8` next to a resolved `7.4.2` guarantees only that the next machine resolves to something *else* — meaning the release you just cut is not the release anyone else gets. This page documents how the repository enforces lockfile alignment before every publish, how it detects and files upgrade chores for packages that *could* have been bumped but were not, and how the chore extension machinery turns those findings into tracked, constitution-aware work.

Sources: [AGENTS.md](AGENTS.md#L175-L215), [.gitignore](.gitignore#L1-L6)

## The Lockfile Alignment Invariant

The fleet's **dependency-bump rule** is explicit and non-negotiable: before any release, you must resolve the lockfile and align the *declared* constraints to what actually resolved. The canonical procedure is a three-step dance — delete the stale lockfile, re-resolve, then rewrite every caret constraint to the version the resolver picked. This is not a suggestion; a publish that skips it produces a release that is, by construction, unreproducible on any machine that has not already resolved the same graph.

```bash
rm -f pubspec.lock
dart pub get                     # or `flutter pub get` for an app
# then set every caret constraint to the version the resolver picked
```

The reason this matters so much in a **federated monorepo** is that the five packages form a dependency graph where each node's constraint is a promise to the next. When `zuraffa_ocr_android` declares `zuraffa_ocr: ^7.6.1` and the resolver actually picks `7.6.1`, the lockfile records that exact pin — but the *declared* constraint is what a downstream consumer sees on pub.dev. If the two diverge, the published artifact lies about its own requirements.

Sources: [AGENTS.md](AGENTS.md#L175-L188)

The `.gitignore` confirms the design intent: `pubspec.lock` is listed alongside `.dart_tool/`, `build/`, and `coverage/` as a **local-only artifact**. The lockfiles exist on disk (one per package, each ~600 lines of resolved transitive pins with sha256 hashes) but never enter version control. This is deliberate — the lockfile is a *build-time* alignment tool, not a *shipped* artifact. What ships is the `pubspec.yaml` constraint, which is why the alignment step is mandatory: it is the only mechanism that keeps the declared constraint honest about what the resolver actually chose.

Sources: [.gitignore](.gitignore#L1-L6), [packages/zuraffa_ocr/pubspec.lock](packages/zuraffa_ocr/pubspec.lock#L1-L3)

## The Upgrade Chore Filing Rule

Lockfile alignment solves half the problem: it ensures the release you cut matches what you resolved. The other half is **what you did *not* upgrade**. After the lockfile dance, `dart pub outdated` (or `flutter pub outdated`) lists every package whose declared constraint refuses an available upgrade. The canonical example cited in the fleet rule is `google_fonts` sitting on `8.2.1` while `9.0.0` is out — an upgrade the release did *not* take.

The rule is precise about what to do with this information: **the publish continues as normal — do not block the release on it — and you MUST file a GitHub chore issue for the available upgrades.** A publish that silently leaves upgrades on the table is not a smaller publish; it is a publish nobody knows is stale. The chore issue must include the package names, the current and available versions, and whether the *constraint* or a *transitive pin* is what holds it back.

Two corollaries sharpen the rule. First, **a `dart pub upgrade` that changes nothing is a signal, not a success** — if the constraint blocks the upgrade, bumping the constraint *is* the fix, and that is exactly the chore issue. Second, **transitive holds are still chore material** — a package held only because a dependency pins it is not this repo's constraint to widen, but it is still an available upgrade a human should decide on.

Sources: [AGENTS.md](AGENTS.md#L190-L210)

The following table summarizes the decision logic an agent or developer applies at publish time:

| Observation from `pub outdated` | Constraint owner | Action | Blocks publish? |
|---|---|---|---|
| Package held by this repo's caret constraint | This repo | File chore issue; bump constraint in a follow-up | No |
| Package held by a transitive pin | Upstream dependency | File chore issue noting the transitive hold | No |
| `dart pub upgrade` changes nothing | This repo's constraint | File chore issue — the constraint *is* the blocker | No |
| Package already at latest resolvable | N/A | No action | No |

Sources: [AGENTS.md](AGENTS.md#L203-L214)

## The Chore Workflow Machinery

Filing the issue is only the first step. The repository carries a full **chore extension** (`.specify/extensions/chore/`) that gives maintenance work — dependency bumps, refactors, asset swaps, config cleanups — the same Spec Kit treatment as features and bugs: scoped, tracked, recorded, and **constitution-aware**. The extension is registered in `.specify/extensions.yml` alongside `bug`, `gh-triage`, `git`, `gym`, `spec-stats`, and `tdd`, confirming it is a first-class workflow citizen.

Sources: [.specify/extensions.yml](.specify/extensions.yml#L1-L11), [.specify/extensions/chore/extension.yml](.specify/extensions/chore/extension.yml#L1-L48)

The chore lifecycle is a five-stage pipeline, each stage producing a Markdown artifact under `.specify/chores/<slug>/`:

```mermaid
flowchart LR
    A["assess<br/>scope + constitution check"] --> B["issue<br/>file GitHub issue"]
    B --> C["implement<br/>apply the change"]
    C --> D["pr<br/>open pull request"]
    E["fetch<br/>load existing issue"] --> A
    A -.->|"assessment.md"| F[(".specify/chores/<slug>/")]
    B -.->|"issue.md"| F
    C -.->|"implement.md"| F
    D -.->|"pr.md"| F
```

The **assess** stage is the gatekeeper: it reads a chore description (pasted text or a URL), consults `.specify/memory/constitution.md`, locates affected paths, judges scope and risk, and writes `assessment.md`. Critically, it **never modifies source files** — it only reads the repository and writes inside the chore directory. The **implement** stage is the only command that edits source, and it treats the assessment's *Proposed Approach*, *Paths likely to change*, and *Constitution Check* as a binding contract; any deviation is logged under **Deviations from Assessment** rather than silently applied.

Sources: [.specify/extensions/chore/README.md](.specify/extensions/chore/README.md#L1-L50), [.specify/extensions/chore/commands/speckit.chore.assess.md](.specify/extensions/chore/commands/speckit.chore.assess.md#L1-L18), [.specify/extensions/chore/commands/speckit.chore.implement.md](.specify/extensions/chore/commands/speckit.chore.implement.md#L1-L39)

The **fetch** stage provides an alternative entry point: when a chore is already tracked as a GitHub issue (which is exactly what the upgrade chore filing rule produces), `speckit.chore.fetch` pulls it by number, URL, or `owner/repo#n` via `gh`, records `issue.md`, and seeds an `assessment.md` draft. This means the upgrade chore issue filed during publish flows directly into the same machinery — no re-entry required. The `gh-triage` extension further automates this by classifying open issues as `bug`, `feature`, `chore`, or `unknown` and routing chores to `chore.fetch` + `chore.assess` by default.

Sources: [.specify/extensions/chore/README.md](.specify/extensions/chore/README.md#L52-L84)

## The In-Family Constraint Graph

The five packages form a strict dependency hierarchy where each adapter depends on both the app-facing package and the shared platform core. The `prepare_for_publish.sh` script enforces **mono-version alignment**: it bumps every package's `version:` field to the release version and rewrites every in-family `zuraffa_ocr:` / `zuraffa_ocr_platform:` constraint to `^$VERSION` in a single sed pass.

Sources: [scripts/prepare_for_publish.sh](scripts/prepare_for_publish.sh#L26-L35)

| Package | Depends on (in-family) | `dependency_overrides` | Role |
|---|---|---|---|
| `zuraffa_ocr` | — (root) | `xml: 7.1.0` | App-facing: `OcrPort`, `OcrService`, typed failures |
| `zuraffa_ocr_platform` | `zuraffa_ocr` | `xml: 7.1.0` | Shared channel-envelope core |
| `zuraffa_ocr_android` | `zuraffa_ocr`, `zuraffa_ocr_platform` | `xml: 7.1.0` | Android adapter |
| `zuraffa_ocr_ios` | `zuraffa_ocr`, `zuraffa_ocr_platform` | `xml: 7.1.0` | iOS adapter |
| `zuraffa_ocr_macos` | `zuraffa_ocr`, `zuraffa_ocr_platform` | `xml: 7.1.0` | macOS adapter |

Sources: [packages/zuraffa_ocr/pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L1-L34), [packages/zuraffa_ocr_platform/pubspec.yaml](packages/zuraffa_ocr_platform/pubspec.yaml#L1-L28), [packages/zuraffa_ocr_android/pubspec.yaml](packages/zuraffa_ocr_android/pubspec.yaml#L1-L30), [packages/zuraffa_ocr_ios/pubspec.yaml](packages/zuraffa_ocr_ios/pubspec.yaml#L1-L30), [packages/zuraffa_ocr_macos/pubspec.yaml](packages/zuraffa_ocr_macos/pubspec.yaml#L1-L30)

Every package carries the same **fleet-wide `dependency_overrides: xml: 7.1.0`** policy. The comment in the root `pubspec.yaml` explains why: graphs that still transitively pull the abandoned `minio` (xml 6.x) must resolve cleanly, so the override pins `xml` to the latest compatible version across the entire fleet. The `restore_dev_setup.sh` script confirms that these overrides are **dev-only and never published** — pub ignores `dependency_overrides` when building the publish archive, so no conversion step is needed. This is a critical hygiene property: the override is a local resolution aid, not a shipped constraint.

Sources: [packages/zuraffa_ocr/pubspec.yaml](packages/zuraffa_ocr/pubspec.yaml#L26-L29), [scripts/restore_dev_setup.sh](scripts/restore_dev_setup.sh#L1-L8)

## Historical Evidence of the Discipline

The root `CHANGELOG.md` is a ledger of the dependency-bump rule in action. Nearly every fleet release entry explicitly references dependency work: `7.3.0` unified `zuraffa` constraints to `^7.3.0` and applied the fleet-wide `xml: 7.1.0` override; `7.4.2` refreshed internal dependencies; `7.5.0` upgraded and pinned dependencies to the latest resolvable versions; `7.6.0` raised `zorphy`/`zorphy_annotation` to `^2.5.1` and adopted `graphql_plus ^5.3.0`. The `0.1.1` entry documents a constraint widening from `^6.2.2` to `^7.0.0` across all five packages with an explicit note that the suite passes unchanged against `7.0.1` — the exact kind of verifiable claim the rule demands.

Sources: [CHANGELOG.md](CHANGELOG.md#L1-L55), [packages/zuraffa_ocr/CHANGELOG.md](packages/zuraffa_ocr/CHANGELOG.md#L1-L20)

The git history corroborates this: commit `e46211c` ("chore: sync fleet AGENTS.md rule and resolved lockfiles") is the commit that introduced the dependency-bump rule itself, and commit `8b45096` ("fix(fleet): post-upgrade verification fixes") shows the rule's verification phase catching real issues — changelog heading format, workspace member overrides, and hard-coded version pins — after an upgrade landed.

## Operational Checklist

The following checklist operationalizes the full dependency hygiene cycle for a release. It is the concrete sequence an agent or developer follows, derived from the fleet rule and the publish pipeline.

| Step | Command / Action | Purpose | Source of truth |
|---|---|---|---|
| 1 | Write `## <version>` entry at top of root `CHANGELOG.md` | Release notes | `PUBLISH.md` workflow |
| 2 | `rm -f pubspec.lock && dart pub get` (per package) | Re-resolve the graph | `AGENTS.md` dependency-bump rule |
| 3 | Rewrite every caret constraint to the resolved version | Lockfile alignment | `AGENTS.md` dependency-bump rule |
| 4 | `dart pub outdated` | Detect held-back upgrades | `AGENTS.md` dependency-bump rule |
| 5 | File GitHub chore issue for each held-back upgrade | Track the stale publish | `AGENTS.md` dependency-bump rule |
| 6 | `./scripts/prepare_for_publish.sh <version>` | Bump versions + align in-family constraints | `PUBLISH.md` |
| 7 | `bash scripts/publish.sh` | Dry-run + publish in order | `PUBLISH.md` |
| 8 | `bash scripts/push_to_master.sh -f` | Merge, tag, push, delete branch | `PUBLISH.md` |

Sources: [PUBLISH.md](PUBLISH.md#L1-L40), [AGENTS.md](AGENTS.md#L175-L214), [scripts/prepare_for_publish.sh](scripts/prepare_for_publish.sh#L1-L58)

## Troubleshooting Common Hygiene Failures

| Symptom | Root cause | Fix |
|---|---|---|
| `pub outdated` lists a package but `dart pub upgrade` changes nothing | This repo's caret constraint blocks the upgrade | File chore issue; bump the constraint in a follow-up PR |
| A transitive package is held back | An upstream dependency pins it | File chore issue noting the transitive hold; do not widen this repo's constraint |
| Sibling `dart pub publish --dry-run` fails | Hosted in-family dependency not yet on pub.dev | Publish in order; each dry-run goes green in turn |
| Release differs from what CI resolved | Lockfile was not re-resolved before publish | Re-run the lockfile dance (steps 2–3 above) |
| `dependency_overrides` appears in published archive | Misconfiguration — pub ignores overrides on publish | Verify `restore_dev_setup.sh` semantics; overrides are dev-only |

Sources: [AGENTS.md](AGENTS.md#L203-L214), [PUBLISH.md](PUBLISH.md#L32-L35), [scripts/restore_dev_setup.sh](scripts/restore_dev_setup.sh#L1-L8)

## Where to Go Next

Having absorbed the dependency hygiene invariant, the natural progression is to understand the **release engineering context** that surrounds it: [Mono-Version Policy and the Publish Branch Pipeline](17-mono-version-policy-and-the-publish-branch-pipeline) explains *why* all five packages share one version number, and [Publish Ordering, Hosted In-Family Dependencies, and Dry-Run Gating](18-publish-ordering-hosted-in-family-dependencies-and-dry-run-gating) details the ordered publish sequence that the hygiene rules feed into. For the chore workflow's broader Spec Kit context, see [The Specification-to-Implementation Lifecycle and Artifact Layout](13-the-specification-to-implementation-lifecycle-and-artifact-layout) and [Red-Green-Refactor Loop and Verification Evidence](15-red-green-refactor-loop-and-verification-evidence). To understand how the fleet's collaboration guardrails enforce these rules at the agent level, proceed to [Agent Rules of Engagement and the Misfire Protocol](20-agent-rules-of-engagement-and-the-misfire-protocol).