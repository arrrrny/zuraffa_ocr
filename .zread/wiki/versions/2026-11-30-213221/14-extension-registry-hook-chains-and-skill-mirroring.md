The Spec-Driven Engineering workflow in this repository is not a monolith; it is a **plugin runtime** assembled at install time from seven independent extension packages, a core integration, and a resolved configuration view. Three artifacts govern that runtime: a machine-readable **extension registry** that records what is installed and with what integrity hash, a compiled **hook-chain file** that merges every extension's lifecycle declarations into ordered, gated chains, and a **skill mirror** that projects each command into the agent host's native skill format. This page dissects those three mechanisms for the advanced developer who needs to extend, debug, or re-wire the workflow without reverse-engineering the engine. It builds directly on the artifact layout introduced in [The Specification-to-Implementation Lifecycle and Artifact Layout](13-the-specification-to-implementation-lifecycle-and-artifact-layout) and the verification loop covered in [Red-Green-Refactor Loop and Verification Evidence](15-red-green-refactor-loop-and-verification-evidence).

## Three Registries, One Compiled View

The runtime is best understood as a separation between **declaration**, **resolution**, and **projection**. Each extension ships a declarative manifest (`extension.yml`) expressing what commands it provides and which lifecycle hooks it wants to inject. The engine reads all manifests, computes an integrity hash per extension, and records the result in a central registry (`.registry`). It then *compiles* the per-extension hook declarations into a single flat, priority-ordered chain map (`extensions.yml`). Finally it *projects* every command into the host integration's skill directory (`.kimi-code/skills/`). The data flows one direction only — from package manifest to registry to compiled chains to mirrored skills — which is why editing a generated file is always the wrong move.

```mermaid
flowchart TD
    subgraph Packages["Extension Packages (.specify/extensions/&lt;id&gt;)"]
        M["extension.yml\n(provides.commands + hooks + requires)"]
        C["commands/*.md"]
    end
    subgraph Registry["Registry Layer"]
        R[".registry\n(version, manifest_hash, registered_commands)"]
    end
    subgraph Compiled["Compiled Configuration"]
        E["extensions.yml\n(installed + settings + hook chains)"]
    end
    subgraph Mirror["Projection Layer"]
        S[".kimi-code/skills/&lt;skill&gt;/SKILL.md"]
        IM["integrations/kimi.manifest.json\n(per-file sha256)"]
    end
    M -->|"hash + register"| R
    M -->|"merge hooks by priority"| E
    R -->|"installed set"| E
    C -->|"transform + metadata.source"| S
    S -->|"integrity"| IM
```

The three layers answer three different questions. The **registry** answers "what is installed and is it intact?" The **compiled `extensions.yml`** answers "when event X fires, which commands run and in what order?" The **mirror plus integration manifest** answers "what does the agent host actually see, and has it drifted?" Keeping these concerns in separate files is what lets an extension be versioned, hash-pinned, and hot-swapped without touching the others. Sources: [extensions.yml](.specify/extensions.yml#L1-L10), [.registry](.specify/extensions/.registry#L1-L22), [kimi.manifest.json](.specify/integrations/kimi.manifest.json#L1-L17)

## The Extension Manifest Contract

Every extension is a self-describing package rooted at `.specify/extensions/<id>/` and anchored by an `extension.yml` whose top-level `extension` block carries identity (`id`, `name`, `version`, `author`, `repository`, `license`). The three operative sections are `requires`, `provides`, and `hooks`. The `requires` block is a **compatibility and dependency contract**: it pins a minimum `speckit_version`, declares external `tools` (with a `required` flag), and — critically — can declare a dependency on *commands owned by other extensions*, which is how cross-extension composition is enforced at install time rather than discovered at runtime.

| Manifest Section | Purpose | Example (tdd) |
|---|---|---|
| `extension.id` / `version` | Registry key and integrity anchor | `tdd` / `1.1.2` |
| `requires.speckit_version` | Minimum engine version gate | `>=0.11.9` |
| `requires.tools` | External binaries with `required` flag | `node` (gym), `gh`+`jq` (gh-triage) |
| `requires.commands` | Commands owned by *other* extensions | bug requires all four `speckit.tdd.*` |
| `provides.commands` | Commands this extension contributes | `speckit.tdd.setup/plan/run/verify` |
| `provides.config` | Optional config file + template | `git-config.yml` from `config-template.yml` |
| `hooks` | Lifecycle injections keyed by event | `before_implement → speckit.tdd.run` |
| `config.defaults` | Fallback values when no config file | gym `exercise_timeout_sec: 60` |

The command-dependency mechanism is the architectural keystone of the whole system. The `bug` extension does not re-implement a test loop; it declares `requires.commands` listing `speckit.tdd.setup`, `speckit.tdd.plan`, `speckit.tdd.run`, and `speckit.tdd.verify`, so the TDD extension must be installed for the bug fix/verify flow to resolve. The `gh-triage` extension goes further, requiring the full command surfaces of both `bug` and `chore` plus the core `speckit.specify`, making it a pure **router** that delegates to whichever workflow owns the issue kind. This is dependency injection at the package layer, and it mirrors the same "fix once, at the layer that owns it" philosophy the collaboration rules enforce. Sources: [tdd/extension.yml](.specify/extensions/tdd/extension.yml#L1-L33), [bug/extension.yml](.specify/extensions/bug/extension.yml#L12-L24), [gh-triage/extension.yml](.specify/extensions/gh-triage/extension.yml#L12-L41)

## The Extension Registry: `.registry`

The registry at `.specify/extensions/.registry` is the engine's source of truth for installed state. It is a JSON document with `schema_version: "1.0"` and an `extensions` map keyed by extension id. Each entry is an **integrity-and-provenance record**: it stores the resolved `version`, the `source` (here always `local`), a `manifest_hash` in `sha256:` form, the `enabled` flag, a `priority`, the `registered_commands` grouped by integration, a `registered_skills` list, and an `installed_at` timestamp. The `manifest_hash` is the drift detector — if the on-disk `extension.yml` no longer hashes to the recorded value, the engine knows the package changed since registration.

| Field | Type | Role |
|---|---|---|
| `version` | semver string | Resolved package version at install |
| `source` | enum | `local` vs remote origin |
| `manifest_hash` | `sha256:…` | Integrity anchor for the manifest |
| `enabled` | bool | Master on/off for the whole extension |
| `priority` | int | Default priority stamped onto its hooks |
| `registered_commands` | map[integration]→[] | Commands projected per host (e.g. `kimi`) |
| `registered_skills` | [] | Skill mirrors owned by the extension (empty here) |
| `installed_at` | ISO-8601 | Install timestamp |

A subtle but important detail is that `registered_commands` is keyed by integration name — every entry in this repository is nested under `"kimi"`, because `integration.json` records `kimi` as the sole installed integration. The `registered_skills` array is empty across all seven extensions, which tells us the registry tracks *command ownership* while the actual skill files are tracked separately by the integration manifest. This division is deliberate: the registry is host-agnostic about *what* is installed, and the per-integration manifest is authoritative about *which files* were written where. Sources: [.registry](.specify/extensions/.registry#L1-L22), [.registry (git entry)](.specify/extensions/.registry#L109-L126), [integration.json](.specify/integration.json#L1-L15)

## Hook Chains: From Declaration to Resolution

A hook chain is the ordered set of commands the engine runs when a lifecycle event fires. Extensions never write chains directly; they only *declare* hooks in their own `extension.yml` under a `hooks:` map keyed by event name (`before_implement`, `after_tasks`, `after_implement`, `before_specify`, and so on). The engine's job is to **collect** every enabled declaration for a given event across all extensions, **sort** them by `priority`, and **stamp** each with its originating extension. The compiled result is the `hooks:` section of `.specify/extensions.yml`, where each event maps to a list of fully-resolved entries carrying `extension`, `command`, `enabled`, `optional`, `priority`, `prompt`, `description`, and `condition`.

```mermaid
flowchart LR
    subgraph Decl["Declarations (per extension.yml)"]
        T["tdd: before_implement → tdd.run (optional:false, prio 10)"]
        G["git: before_implement → git.commit (optional:true, prio 10)"]
        Y["gym: before_implement → gym.gate (optional:true, prio 10)"]
    end
    subgraph Engine["Resolution Engine"]
        COL["collect by event"]
        SORT["stable sort by priority asc"]
    end
    subgraph Chain["Compiled Chain (extensions.yml)"]
        SEQ["before_implement:\n 1. gym.gate (optional)\n 2. tdd.run (BLOCKING)\n 3. git.commit (optional)"]
    end
    T --> COL
    G --> COL
    Y --> COL
    COL --> SORT --> SEQ
```

The event taxonomy is symmetric: for every core command there is a `before_<x>` and an `after_<x>` slot. The `git` extension exploits this symmetry exhaustively, registering `speckit.git.commit` against *both* sides of constitution, specify, clarify, plan, tasks, implement, checklist, analyze, and taskstoissues — eighteen hook declarations from one extension. The `tdd` extension is surgical by comparison, injecting only three: `speckit.tdd.plan` after tasks, `speckit.tdd.run` before implement, and `speckit.tdd.verify` after implement. When the engine compiles these, same-priority hooks (everything defaults to `priority: 10`) retain their declaration order as a stable sort, which is why reading the compiled `extensions.yml` is the only reliable way to know the true execution order. Sources: [extensions.yml (before_implement chain)](.specify/extensions.yml#L11-L39), [git/extension.yml (full hook surface)](.specify/extensions/git/extension.yml#L42-L130), [tdd/extension.yml (hooks)](.specify/extensions/tdd/extension.yml#L35-L54)

## Hook Priority and the Optional Gate

Two flags turn a flat list into a *gated* chain, and understanding them is essential to reasoning about why `/speckit.implement` sometimes blocks and sometimes runs straight through. The **`optional`** flag is the gate: when `optional: false`, spec-kit *waits* for the hook to complete before proceeding, and the engine only honors that wait for non-optional hooks. The TDD extension documents this precisely in a source comment — an *optional* pre-hook merely prints its offer and `/speckit.implement` then writes the whole feature in the same run, which is the exact failure the blocking hook exists to prevent. The **`enabled`** flag is the operator's kill switch: setting `enabled: false` in the compiled `extensions.yml` opts out without uninstalling the extension. The global **`auto_execute_hooks: true`** setting under `settings:` means the engine runs these chains automatically rather than prompting at each step.

| Flag | Location | `true` behavior | `false` behavior |
|---|---|---|---|
| `optional` | compiled entry | Print offer, continue without waiting | Block until hook completes |
| `enabled` | compiled entry | Hook participates in the chain | Hook skipped entirely |
| `auto_execute_hooks` | `settings` | Chains run without prompting | Operator confirms each hook |
| `condition` | compiled entry | (reserved) gate predicate | `null` = always eligible |
| `priority` | compiled entry | Lower runs earlier | Higher runs later |

The practical consequence is a precedence rule the advanced developer must internalize: a single `optional: false` hook anywhere in a chain converts that whole event into a blocking gate, regardless of how many optional hooks surround it. In this repository the only non-optional hooks are `git.initialize` before constitution, `git.feature` before specify, and `tdd.run` before implement — the three moments where running ahead would corrupt state (no repo, no branch, no test-first evidence). Everything else is a convenience the operator can wave through. Sources: [extensions.yml (settings)](.specify/extensions.yml#L9-L10), [tdd/extension.yml (optional:false rationale)](.specify/extensions/tdd/extension.yml#L41-L49), [extensions.yml (before_specify blocking)](.specify/extensions.yml#L85-L93)

## Skill Mirroring: Command → SKILL.md

Skill mirroring is the projection step that makes an extension's commands executable by the agent host. The host in this repository is `kimi`, selected in `init-options.json` (`"ai": "kimi"`, `"ai_skills": true`), with `integration.json` pinning `script: "sh"` and `invoke_separator: "-"`. Mirroring is a **two-stage transform**. First, each command markdown (e.g. `commands/speckit.tdd.run.md`) is wrapped into a `SKILL.md` with YAML frontmatter and staged inside the extension at `.specify/extensions/<id>/.specify-dev/agent-commands/kimi/<skill>/SKILL.md`. Second, that staged skill is mirrored verbatim to the integration root at `.kimi-code/skills/<skill>/SKILL.md`. The two files are byte-identical in this repository, confirming the second stage is a copy, not a re-render.

```mermaid
flowchart LR
    CMD["commands/speckit.tdd.run.md\n(frontmatter: description only)"]
    STAGE[".specify-dev/agent-commands/kimi/\nspeckit-tdd-run/SKILL.md\n(+ name, compatibility, metadata.source)"]
    MIRROR[".kimi-code/skills/\nspeckit-tdd-run/SKILL.md\n(identical copy)"]
    CMD -->|"add frontmatter\nmetadata.source = tdd:commands/…"| STAGE
    STAGE -->|"copy to integration root"| MIRROR
```

The frontmatter transform is mechanical and reversible. The source command carries only a `description` in its frontmatter; the staged skill adds `name` (the command id with dots replaced by the `invoke_separator`, so `speckit.tdd.run` → `speckit-tdd-run`), a `compatibility` line, and a `metadata` block whose `source` field points *back* to the originating command as `<extension>:commands/<file>`. That back-reference is the provenance link that lets the engine re-derive any skill from its package and detect when a mirror has gone stale. The body below the frontmatter is copied unchanged, which is why the `zfa tdd run` dispatch instructions, the honest-stop handling, and the fallback path are identical across the command, the staged skill, and the mirror. Sources: [speckit.tdd.run.md (source)](.specify/extensions/tdd/commands/speckit.tdd.run.md#L1-L18), [agent-commands SKILL.md (staged)](.specify/extensions/tdd/.specify-dev/agent-commands/kimi/speckit-tdd-run/SKILL.md#L1-L18), [kimi SKILL.md (mirror)](.kimi-code/skills/speckit-tdd-run/SKILL.md#L1-L18), [init-options.json](.specify/init-options.json#L1-L9)

The scale of the mirror is the sum of all extension commands plus the core integration's own skills. Seven extensions contribute 32 command skills (bug 6, chore 5, git 5, gym 5, spec-stats 5, tdd 4, gh-triage 2), and the core `speckit` integration contributes 10 (specify, plan, tasks, implement, clarify, constitution, checklist, analyze, converge, taskstoissues), for exactly 42 directories under `.kimi-code/skills/`. The `metadata.source` prefix disambiguates origin: extension skills read `tdd:commands/…` or `git:commands/…`, while core skills are authored by `github-spec-kit` with no extension prefix. Sources: [kimi SKILL.md metadata](.kimi-code/skills/speckit-git-commit/SKILL.md#L1-L8), [.registry (command totals)](.specify/extensions/.registry#L10-L126)

## Integrity Tracking and the Manifest Hash Chain

Integrity is tracked at two granularities, and conflating them is the most common source of confusion when debugging drift. **Per-extension** integrity lives in `.registry` as a single `manifest_hash` covering the extension's manifest — one hash per package. **Per-file** integrity for the mirrored output lives in the integration manifests: `kimi.manifest.json` records a sha256 for each of the 10 core skill files it owns, and `speckit.manifest.json` records a sha256 for each script and template the core integration installs. Extension-contributed skills are *not* listed in `kimi.manifest.json`; their integrity is subsumed under the owning extension's `manifest_hash`. This is why the `files` map in `kimi.manifest.json` contains only the ten core skills and nothing from `bug`, `tdd`, or `git`.

| Manifest | Granularity | Covers | Example key |
|---|---|---|---|
| `.registry` | per-extension | One `manifest_hash` per package | `tdd → sha256:3953…` |
| `kimi.manifest.json` | per-file | 10 core skill files | `.kimi-code/skills/speckit-plan/SKILL.md` |
| `speckit.manifest.json` | per-file | Scripts + templates | `.specify/scripts/bash/common.sh` |

The workflow layer sits orthogonally to all of this. `workflow-registry.json` registers the bundled `speckit` workflow ("Full SDD Cycle", `source: bundled`), and `workflows/speckit/workflow.yml` defines it as a `requires` + `inputs` + `steps` document whose steps reference core commands and interleave `type: gate` review steps with `on_reject: abort`. The workflow's `requires.integrations.any` list is explicitly documented as a non-exhaustive compatibility hint rather than a closed set, which is the same "advisory, not authoritative" philosophy that governs the `registered_commands` map — the engine resolves against whatever integration the project was initialized with, not against a hard-coded allow-list. Sources: [kimi.manifest.json](.specify/integrations/kimi.manifest.json#L1-L17), [speckit.manifest.json](.specify/integrations/speckit.manifest.json#L1-L17), [workflow-registry.json](.specify/workflows/workflow-registry.json#L1-L13), [workflow.yml](.specify/workflows/speckit/workflow.yml#L9-L40)

## Extending the System: Adding an Extension

For the advanced developer, adding capability is a four-step contract, not an edit to generated files. First, author a new package directory `.specify/extensions/<id>/` with an `extension.yml` declaring identity, `requires` (including any `commands` owned by other extensions you compose against), `provides.commands` pointing at `commands/*.md` files, and a `hooks` map. Second, let the engine register it — it will compute the `manifest_hash`, add the `.registry` entry with `registered_commands` nested under the active integration, and merge your hooks into the compiled `extensions.yml` at your declared `priority`. Third, the engine mirrors each command into `.kimi-code/skills/<skill>/SKILL.md` with the `metadata.source` back-reference. Fourth, if you need a review gate in the top-level flow, extend `workflows/speckit/workflow.yml` with a `type: gate` step rather than hard-coding a wait into a command.

The discipline that keeps this safe is the same one-directional flow described at the top of the page: never edit `.registry`, `extensions.yml`, or `.kimi-code/skills/` by hand, because they are all derived. To disable a hook, flip `enabled: false` in the compiled `extensions.yml` (the documented opt-out). To change execution order, change `priority` in the source `extension.yml` and let the engine recompile. To change what the agent sees, edit the source `commands/*.md` and re-mirror. Each of these preserves the hash chain, which is what lets the next install detect tampering and re-derive cleanly. Sources: [tdd/extension.yml (manifest template)](.specify/extensions/tdd/extension.yml#L1-L54), [extensions.yml (compiled opt-out surface)](.specify/extensions.yml#L9-L39), [workflow.yml (gate step pattern)](.specify/workflows/speckit/workflow.yml#L49-L65)

## Where to Go Next

Having traced how extensions register, how their hooks compile into gated chains, and how their commands mirror into host skills, the natural next step is to see those chains drive an actual feature. [Red-Green-Refactor Loop and Verification Evidence](15-red-green-refactor-loop-and-verification-evidence) follows the `before_implement → tdd.run` blocking gate into the loop itself and the evidence it records. For the portfolio-level consumers of the `spec-stats` extension's output, continue to [Spec Portfolio Dashboards and Health Views](16-spec-portfolio-dashboards-and-health-views). To understand the artifact directories these registries sit inside, return to [The Specification-to-Implementation Lifecycle and Artifact Layout](13-the-specification-to-implementation-lifecycle-and-artifact-layout).