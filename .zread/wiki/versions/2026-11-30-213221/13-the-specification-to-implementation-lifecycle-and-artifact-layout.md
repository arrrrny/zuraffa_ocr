This page explains how a raw feature idea travels through the **spec-kit** workflow to become a checked, executable task list — and where every intermediate document physically lands on disk. It is the map you read before touching any single command: the *why* behind the `specs/NNNN-slug/` folder, the deterministic scripts that create it, the review gates that separate one phase from the next, and the hook chains that wrap each phase in git and TDD side-effects. By the end you will understand the lifecycle as a **pipeline of artifacts**, each produced by exactly one command, each validated before the next begins.

The scope here is deliberately the *spine* of the workflow. The mechanics of the extension registry and hook executor belong to [Extension Registry, Hook Chains, and Skill Mirroring](14-extension-registry-hook-chains-and-skill-mirroring); the red-green-refactor detail behind the TDD hooks belongs to [Red-Green-Refactor Loop and Verification Evidence](15-red-green-refactor-loop-and-verification-evidence); the portfolio dashboards that read these artifacts belong to [Spec Portfolio Dashboards and Health Views](16-spec-portfolio-dashboards-and-health-views).

## Two Layers: The `.specify/` Core and the Skill Mirrors

The workflow is built from two cooperating layers that must be understood together. The first is the **`.specify/` directory** — the portable, agent-agnostic spec-kit core. It carries the templates, the deterministic bash scripts, the constitution memory, the integration binding, and the workflow definition. The second is the **`.kimi-code/skills/` tree** — one `SKILL.md` per command, each a thin, frontmatter-tagged mirror whose `metadata.source` points back at the core template it implements. The `speckit-specify` skill, for example, declares `source: "templates/commands/specify.md"`, making the lineage from core template to invokable skill explicit and traceable.

The two layers are bound together by `.specify/integration.json`, which records that the active integration is `kimi` and that its `invoke_separator` is `"-"`. That single field is why the skills are named `speckit-specify` (hyphenated) rather than `speckit.specify` (dotted): the core's `format_speckit_command` helper rewrites `speckit.git.commit` into `/speckit-git-commit` at invocation time, so a hook declared with dots in the registry is dispatched to the hyphenated skill the Kimi integration actually exposes.
Sources: [speckit-specify/SKILL.md](.kimi-code/skills/speckit-specify/SKILL.md#L1-L8), [integration.json](.specify/integration.json#L1-L15), [common.sh](.specify/scripts/bash/common.sh#L295-L313)

The repository is initialized for **sequential** feature numbering (`feature_numbering: "sequential"`), which fixes the shape of every feature folder as a zero-padded `NNN-slug` rather than a timestamp. This is the single most consequential configuration value for artifact layout, because it determines whether your specs read `specs/003-user-auth/` or `specs/20260319-143022-user-auth/`.
Sources: [init-options.json](.specify/init-options.json#L1-L9), [specs/README.md](specs/README.md#L1-L5)

## The Lifecycle as a Pipeline of Artifacts

The authoritative description of the loop lives in the workflow definition, which names itself the **"Full SDD Cycle"** and runs `specify → plan → tasks → implement with review gates`. The crucial architectural detail is that the pipeline is not a straight line: it is interrupted twice by explicit **gate** steps that offer `approve`/`reject` and `abort` on rejection. A spec is reviewed before planning begins, and a plan is reviewed before tasks are generated — the workflow refuses to let a human skip from a draft straight to implementation.

The diagram below traces the flow, annotating each command with the artifact it produces and each gate with its rejection behavior. Read it as a state machine: the system is only ever in one phase, and forward motion requires the preceding gate to read `approve`.

```mermaid
flowchart TD
    A([Feature idea]) --> B[speckit.specify]
    B --> C[spec.md + checklists/requirements.md]
    C --> G1{review-spec gate}
    G1 -->|reject| X[abort]
    G1 -->|approve| D[speckit.plan]
    D --> E[plan.md + research.md + data-model.md + contracts/ + quickstart.md]
    E --> G2{review-plan gate}
    G2 -->|reject| X
    G2 -->|approve| F[speckit.tasks]
    F --> H[tasks.md]
    H --> I[speckit.implement]
    I --> J([Implemented + verified])
```

The four commands are not invoked directly by the engine in this repository — they are dispatched through the active integration, so each `command: speckit.plan` in the workflow resolves to the `/speckit-plan` skill. The `requires` block documents a compatibility floor of `speckit_version >= 0.8.5` and lists the core commands as an advisory (non-exhaustive) set, underscoring that the four phases are the stable contract while the surrounding integrations are swappable.
Sources: [workflow.yml](.specify/workflows/speckit/workflow.yml#L1-L78)

## The Per-Feature Artifact Layout

Every feature owns a single self-contained directory under `specs/`, and the plan template enumerates its canonical contents. The layout is intentionally flat and text-only: each file is a markdown document with a single producer, so the folder is a complete, reviewable record of the feature's descent from idea to task list. The `tasks.md` line is annotated in the template itself as *"Phase 2 output … NOT created by /speckit-plan"*, reinforcing that each artifact has exactly one owner.

```text
specs/003-user-auth/
├── spec.md                 # /speckit-specify
├── checklists/
│   └── requirements.md     # /speckit-specify (quality validation)
├── plan.md                 # /speckit-plan (via setup-plan.sh)
├── research.md             # /speckit-plan  (Phase 0)
├── data-model.md           # /speckit-plan  (Phase 1)
├── contracts/              # /speckit-plan  (Phase 1)
├── quickstart.md           # /speckit-plan  (Phase 1)
├── tasks.md                # /speckit-tasks (via setup-tasks.sh)
└── tdd/                    # tdd extension hooks (optional)
    ├── test-list.md        #   after_tasks → speckit.tdd.plan
    └── verification.md     #   after_implement → speckit.tdd.verify
```

The table below is the load-bearing reference for the whole page: it maps each artifact to the command that produces it, the template or script that seeds it, and the phase in which it appears. When you are unsure *which* command to run to (re)generate a file, this is the lookup.

| Artifact | Producing command | Seed / mechanism | Phase |
|----------|-------------------|------------------|-------|
| `spec.md` | `speckit.specify` | `spec-template.md` copied by the specify workflow | Specify |
| `checklists/requirements.md` | `speckit.specify` | `checklist-template.md` structure, generated inline | Specify (validation) |
| `plan.md` | `speckit.plan` | `setup-plan.sh` copies `plan-template.md` | Plan |
| `research.md` | `speckit.plan` | Phase 0 — resolves every `NEEDS CLARIFICATION` | Plan (Phase 0) |
| `data-model.md` | `speckit.plan` | Phase 1 — entities from the spec | Plan (Phase 1) |
| `contracts/` | `speckit.plan` | Phase 1 — interface contracts | Plan (Phase 1) |
| `quickstart.md` | `speckit.plan` | Phase 1 — runnable validation guide | Plan (Phase 1) |
| `tasks.md` | `speckit.tasks` | `setup-tasks.sh` resolves `tasks-template.md` | Tasks |
| `tdd/test-list.md` | `speckit.tdd.plan` (hook) | `after_tasks` optional hook | Post-tasks |
| `tdd/verification.md` | `speckit.tdd.verify` (hook) | `after_implement` optional hook | Post-implement |

Sources: [plan-template.md](.specify/templates/plan-template.md#L45-L57), [speckit-plan/SKILL.md](.kimi-code/skills/speckit-plan/SKILL.md#L109-L156), [speckit-specify/SKILL.md](.kimi-code/skills/speckit-specify/SKILL.md#L143-L182), [extensions.yml](.specify/extensions.yml#L40-L75)

The `spec.md` itself is a strongly structured document: prioritized, independently-testable user stories (P1, P2, P3…), functional requirements with `FR-NNN` identifiers, measurable success criteria with `SC-NNN` identifiers, and an assumptions section — all technology-agnostic by design. The template caps ambiguity with a hard rule of **at most three `[NEEDS CLARIFICATION]` markers**, ranked by scope, then security, then UX impact, so the spec cannot ship riddled with open questions.
Sources: [spec-template.md](.specify/templates/spec-template.md#L11-L131), [speckit-specify/SKILL.md](.kimi-code/skills/speckit-specify/SKILL.md#L121-L128)

## Naming, Numbering, and Context Resolution

The feature directory name is computed deterministically from the description, and the rules are worth internalizing because they explain the `NNN-` prefix you see everywhere. The `create-new-feature.sh` script scans existing `specs/` subdirectories, extracts the highest sequential prefix, and adds one — forcing base-10 interpretation so `010` is ten, not octal eight. It then builds a slug by lowercasing, stripping stop words (`the`, `add`, `for`…), keeping meaningful words of length ≥ 3 (or genuine acronyms), and joining the first three-to-four with hyphens.

A subtle but important design decision is that the **spec directory name and the git branch name are independent**. The `before_specify` hook (`speckit.git.feature`) creates the branch, while the specify workflow creates the directory; they may coincide but neither dictates the other. The branch is additionally capped at GitHub's 244-byte limit, truncating the slug at a word boundary if necessary. A `--dry-run` mode computes the name and paths without touching the filesystem, which is the safe way to preview a feature's identity before committing to it.
Sources: [create-new-feature.sh](.specify/scripts/bash/create-new-feature.sh#L93-L114), [create-new-feature.sh](.specify/scripts/bash/create-new-feature.sh#L200-L269), [speckit-specify/SKILL.md](.kimi-code/skills/speckit-specify/SKILL.md#L107-L110), [speckit.git.feature.md](.specify/extensions/git/commands/speckit.git.feature.md#L1-L83)

Once a directory exists, every downstream command must find it again without relying on the current git branch. This is the job of **context resolution**, and it follows a strict priority chain. The `get_feature_paths` function resolves the feature directory from, in order: an explicit `SPECIFY_FEATURE_DIRECTORY` environment variable, then the `feature_directory` key persisted in `.specify/feature.json`, and finally a hard error if neither is present. The persisted `feature.json` is written by the specify workflow precisely so that `/speckit-plan` and `/speckit-tasks` can locate the feature in a fresh session.

The same function emits the full set of path variables the scripts and skills consume — `FEATURE_SPEC`, `IMPL_PLAN`, `TASKS`, `RESEARCH`, `DATA_MODEL`, `QUICKSTART`, and `CONTRACTS_DIR` — all derived from the single resolved `FEATURE_DIR`. This is why the artifacts never need to be passed around by hand: the path layout is a convention, and `common.sh` is the one place that encodes it.
Sources: [common.sh](.specify/scripts/bash/common.sh#L163-L231), [common.sh](.specify/scripts/bash/common.sh#L90-L161)

## The Scripts as the Deterministic Substrate

The commands are the *intelligence* of the workflow, but the bash scripts are its *deterministic substrate* — the parts that must behave identically every run regardless of which agent is driving. Each script has a narrow, single responsibility, and the skills call them rather than reimplementing their logic. `find_specify_root` anchors everything by walking upward until it finds a `.specify/` directory, which is what lets a command run correctly from any subdirectory of the repo.

| Script | Responsibility | Key options |
|--------|----------------|-------------|
| `common.sh` | Repo-root discovery, feature-path resolution, template resolution, JSON escaping | sourced by all others |
| `create-new-feature.sh` | Compute name/number, create `specs/NNN-slug/`, copy `spec-template`, persist `feature.json` | `--json`, `--dry-run`, `--short-name`, `--number`, `--timestamp` |
| `setup-plan.sh` | Idempotently copy `plan-template.md` → `plan.md`, emit paths | `--json` |
| `setup-tasks.sh` | Validate `plan.md`+`spec.md`, resolve `tasks-template`, list `AVAILABLE_DOCS` | `--json` |
| `check-prerequisites.sh` | Gate a phase: require `plan.md` (and `tasks.md`), enumerate docs | `--json`, `--require-tasks`, `--include-tasks`, `--paths-only` |

The idempotency guarantees matter for the lifecycle's integrity. `setup-plan.sh` refuses to overwrite an existing `plan.md`, and `setup-tasks.sh` **fails loudly** if `plan.md` or `spec.md` is missing, instructing the operator to run the prior command first. This is the script-level enforcement of the pipeline order: you cannot generate tasks for a feature that has no plan, and you cannot plan a feature that has no spec.
Sources: [setup-plan.sh](.specify/scripts/bash/setup-plan.sh#L38-L63), [setup-tasks.sh](.specify/scripts/bash/setup-tasks.sh#L30-L58), [check-prerequisites.sh](.specify/scripts/bash/check-prerequisites.sh#L120-L157), [common.sh](.specify/scripts/bash/common.sh#L4-L25)

## Template Resolution and the Constitution Gate

Templates are not read from a single hard-coded path; they are resolved through a **priority stack** so that projects can override core behavior without forking it. `resolve_template` checks, in order: project overrides in `.specify/templates/overrides/`, installed presets under `.specify/presets/<id>/templates/`, extension-provided templates under `.specify/extensions/<id>/templates/`, and finally the core `.specify/templates/`. The `setup-tasks.sh` script leans on this: if it cannot resolve `tasks-template` from any layer, it aborts with an explicit remediation message rather than silently generating an empty task list.

The plan phase carries the workflow's most important quality gate: the **Constitution Check**. The plan template marks it as a gate that *"Must pass before Phase 0 research. Re-check after Phase 1 design."* — meaning the plan is validated against the project's governing principles twice, once before research and once after design. Any violation must be justified in a `Complexity Tracking` table that forces the author to name the simpler alternative that was rejected and why. The constitution itself lives at `.specify/memory/constitution.md` and, in this repository, is still the unfilled template — the principles are placeholders awaiting ratification.
Sources: [common.sh](.specify/scripts/bash/common.sh#L346-L360), [setup-tasks.sh](.specify/scripts/bash/setup-tasks.sh#L52-L58), [plan-template.md](.specify/templates/plan-template.md#L39-L43), [plan-template.md](.specify/templates/plan-template.md#L106-L113), [constitution.md](.specify/memory/constitution.md#L1-L51)

## Hook Chains Wrapping Each Phase

No phase runs in isolation. The `.specify/extensions.yml` registry wraps every command in `before_*` and `after_*` hook chains, and `settings.auto_execute_hooks: true` means mandatory hooks fire automatically. The hooks are what make the lifecycle *safe by default*: a git commit is offered around nearly every phase, a feature branch is created before specify, and — most consequentially — the `before_implement` chain includes a **mandatory** `speckit.tdd.run` hook (`optional: false`) that drives behavioral tasks through red-green-refactor before implementation proceeds.

| Phase | `before_*` hooks | `after_*` hooks |
|-------|------------------|-----------------|
| specify | `git.feature` (mandatory) | `git.commit` (optional) |
| clarify | `git.commit` (optional) | `git.commit` (optional) |
| plan | `git.commit` (optional) | `git.commit` (optional) |
| tasks | `git.commit` (optional) | `tdd.plan` (optional), `git.commit` (optional) |
| implement | `gym.gate` (optional), **`tdd.run` (mandatory)**, `git.commit` (optional) | `tdd.verify` (optional), `git.commit` (optional) |

The mandatory `before_specify` hook is the reason the branch exists before the first word of the spec is written, and the mandatory `tdd.run` before implement is the reason the red-green loop is not optional for this repository. The distinction between `optional: true` and `optional: false` is the single most important field for understanding which side-effects a human must approve versus which the engine enforces. The full mechanics of how these chains are parsed, prioritized, and executed are covered in [Extension Registry, Hook Chains, and Skill Mirroring](14-extension-registry-hook-chains-and-skill-mirroring), and the TDD loop itself in [Red-Green-Refactor Loop and Verification Evidence](15-red-green-refactor-loop-and-verification-evidence).
Sources: [extensions.yml](.specify/extensions.yml#L1-L93), [extensions.yml](.specify/extensions.yml#L112-L165), [speckit-implement/SKILL.md](.kimi-code/skills/speckit-implement/SKILL.md#L19-L53)

## The Task Artifact: From Plan to Executable Checklist

The terminal artifact of the planning pipeline is `tasks.md`, and its structure is the bridge between specification and code. The tasks template organizes work into ordered phases — **Setup** (shared infrastructure), **Foundational** (blocking prerequisites that gate all stories), one phase **per user story** in priority order, and a final **Polish** phase — with a strict per-task grammar: `- [ ] T001 [P] [US1] Description with file path`. The `[P]` marker denotes parallelizable work on distinct files, and the `[US1]` label binds a task to its originating user story for traceability.

This organization is what makes **incremental delivery** possible: the template's implementation strategy declares User Story 1 as the MVP, to be completed, validated, and demoed before User Story 2 begins. Because each story is independently testable, the lifecycle can stop after any story and still ship value — the artifact layout is designed so that "done" is a matter of which phases you have checked off, not an all-or-nothing gate.
Sources: [tasks-template.md](.specify/templates/tasks-template.md#L48-L99), [tasks-template.md](.specify/templates/tasks-template.md#L163-L196), [tasks-template.md](.specify/templates/tasks-template.md#L213-L253), [speckit-tasks/SKILL.md](.kimi-code/skills/speckit-tasks/SKILL.md#L138-L174)

## Reading Path

With the lifecycle and its artifact layout in hand, the natural next steps deepen one layer at a time. Read [Extension Registry, Hook Chains, and Skill Mirroring](14-extension-registry-hook-chains-and-skill-mirroring) to see how the `extensions.yml` chains you met above are actually parsed and dispatched, then [Red-Green-Refactor Loop and Verification Evidence](15-red-green-refactor-loop-and-verification-evidence) for the mandatory `tdd.run` behavior that gates implementation, and finally [Spec Portfolio Dashboards and Health Views](16-spec-portfolio-dashboards-and-health-views) to see how the `specs/` artifacts are aggregated into a health view across features. If you have not yet created your first feature, return to [Quick Start: From Clone to First Compiled Module](2-quick-start-from-clone-to-first-compiled-module) and run the specify → plan → tasks sequence against a real description to watch this layout materialize.