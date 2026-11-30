The **spec-stats** extension is the observability layer of the Spec-Driven Engineering workflow. Where the other extensions *produce* artifacts (specs, plans, tasks, tests), spec-stats *reads* them back and answers a single question at a glance: **across the whole portfolio, what stage is every feature at, how far along is it, and is its test evidence green?** It ships one Node engine and five thin command wrappers, four of which are strictly read-only and one of which (`runs`) is the only place that actually executes your test suite. This page walks a beginner through how the dashboard is built, how "health" is derived, and what each on-demand view is for.

Sources: [extension.yml](.specify/extensions/spec-stats/extension.yml#L1-L64), [README.md](.specify/extensions/spec-stats/README.md#L1-L14)

## The Five Commands and How They Relate

Every command is a thin wrapper that calls the same bundled engine, `scripts/spec-stats.mjs`, with a different subcommand. The engine always reads relative to the current working directory (the host project), so the same script serves any project that has a `specs/` tree. The diagram below shows the single scan at the center: `report`, `open`, and `not-green` all re-run the scan and format it differently, `runs` executes tests and records the outcome, and `reconcile` is the only command that writes back into your spec files.

```mermaid
flowchart TD
    ENG["spec-stats.mjs engine"]
    SCAN["scan() — read specs/*/"]
    RENDER["renderMarkdown()"]
    REPORT["report<br/>(read-only)"]
    OPEN["open<br/>(read-only)"]
    NG["not-green<br/>(read-only)"]
    RUNS["runs<br/>(executes tests)"]
    RECON["reconcile<br/>(writes tasks.md)"]

    REPORT --> ENG
    OPEN --> ENG
    NG --> ENG
    RUNS --> ENG
    RECON --> ENG
    ENG --> SCAN
    SCAN --> RENDER
    RENDER --> REPORT
    SCAN --> OPEN
    SCAN --> NG
    RUNS --> RUNSJSON[".specify/stats/runs.json"]
    RECON --> TASKS["specs/*/tasks.md"]
```

The extension registers itself under the `speckit.spec-stats.*` namespace and declares `node` as a required tool and `git` as optional. The `emoji` config flag exists precisely so the output can be turned off in CI or log-parsing environments where box-drawing and emoji would be noise.

Sources: [extension.yml](.specify/extensions/spec-stats/extension.yml#L21-L44), [spec-stats.mjs](.specify/extensions/spec-stats/scripts/spec-stats.mjs#L1-L24), [speckit.spec-stats.report.md](.specify/extensions/spec-stats/commands/speckit.spec-stats.report.md#L20-L36)

## The Scan: Turning Folders Into a Data Model

Everything begins with `scan()`, which lists every directory under `specs/` whose name starts with a digit, parses the leading number and the slug, and then derives a small record per feature. The two derived fields that matter most are **stage** and **progress**, and both come from simple, deterministic filesystem rules rather than any hidden state.

Stage is an **ordered pipeline** — the engine reports the furthest stage a feature has reached, checking file presence in order and falling through until a condition fails. A feature with a `tasks.md` but zero checked boxes is `tasked`, not `implementing`; it only becomes `implementing` once at least one box is checked, and `complete` only when every box is checked.

| Stage | Condition (first failing check wins) |
|-------|--------------------------------------|
| `absent` | no `spec.md` |
| `specified` | `spec.md` exists, no `plan.md` |
| `planned` | `plan.md` exists, no `tasks.md` |
| `tasked` | `tasks.md` exists but 0 tasks or 0 checked |
| `implementing` | at least one task checked, not all |
| `complete` | `tasks.md` exists and all tasks checked |

Progress is counted by scanning `tasks.md` line by line for `- [ ]` / `- [x]` / `- [X]` markers, and `lastUpdated` prefers `git log -1` (commit date + short sha) when a `.git` directory is present, falling back to filesystem mtime otherwise.

Sources: [spec-stats.mjs](.specify/extensions/spec-stats/scripts/spec-stats.mjs#L74-L126), [README.md](.specify/extensions/spec-stats/README.md#L148-L161)

## The Dashboard: Portfolio Summary, At a Glance, and TDD Deep Stats

`renderMarkdown()` turns the scan into three sections. The **Portfolio Summary** is a count of features per stage. The **At a Glance** table is rendered with a small UTF-8 box-drawing helper (`boxTable`) that pads every column to a fixed width, giving a clean monospace table with columns `#`, `feature`, `stage`, and `progress`. When the TDD extension is detected in the project, a third section, **TDD Deep Stats**, appears.

The engine decides TDD is "installed" by checking for either `.specify/memory/tdd-profile.md` or `.specify/extensions/tdd`. When present, it reads each feature's `tdd/test-list.md`, counts behavior rows by their ID prefix, and derives a `loop` mode. This is what lets you see, per feature, how far the red-green-refactor loop has actually progressed — not just whether tasks are checked.

| TDD Column | Meaning |
|------------|---------|
| `A` | acceptance behaviors (`A1`, `A2`, …) |
| `U` | unit behaviors (`U1`, `U2`, …) |
| `char` | characterization behaviors (`kind: characterization`) |
| `DONE` | behaviors currently in the `DONE` state |
| `loop` | `full`, `outer-only`, `inside-out`, or `absent` |
| `tasks.md` | `updated` (behavior markers present) or `absent` |

A `total` row sums the numeric columns so the whole portfolio's TDD posture is visible in one line. The `loop` value is derived mechanically: if there are no unit behaviors it is `outer-only`; otherwise it is `inside-out` when the frontmatter says so, and `full` by default.

Sources: [spec-stats.mjs](.specify/extensions/spec-stats/scripts/spec-stats.mjs#L148-L183), [spec-stats.mjs](.specify/extensions/spec-stats/scripts/spec-stats.mjs#L231-L330), [README.md](.specify/extensions/spec-stats/README.md#L16-L29)

## Health Views: `open` and `not-green`

"Health" in spec-stats is deliberately conservative — the guiding principle is that the tool **never claims green without evidence**. The two health-oriented views answer complementary questions.

The **`open`** view lists every feature that is not `complete` (and not `absent`), computes how many days have passed since its last update, and flags a `⚠️ stale` marker when that age exceeds `stale_after_days` (default 14). It is the "what still needs attention, and what has gone quiet?" view.

The **`not-green`** view is the test-evidence view. In the current engine it scans every feature that has a `tdd/test-list.md` and reports those with **zero `DONE` behaviors**, quoting the loop mode so you know whether the inner (unit) loop was ever derived. For red-suite evidence specifically, the command directs you to the feature's `tdd/cycle-log.md`.

| View | Question it answers | Key signal |
|------|--------------------|-----------|
| `open` | What is unfinished, and what is going stale? | stage + days-since-update + stale flag |
| `not-green` | Which TDD-tracked features have no passing behavior yet? | TDD list present but `DONE = 0` |

A note on precision: the extension's README and 1.0.0 changelog describe an earlier `green`/`red`/`unknown` health column sourced from `tdd/cycle-log.md`. In the shipped 1.2.0 engine, the rendered dashboard does not include that column; the health signal is expressed through the `not-green` view's `DONE`-count logic and the TDD Deep Stats table. Treat the README's colored dashboard as illustrative of the concept, and the engine as the source of truth for current behavior.

Sources: [spec-stats.mjs](.specify/extensions/spec-stats/scripts/spec-stats.mjs#L336-L369), [speckit.spec-stats.open.md](.specify/extensions/spec-stats/commands/speckit.spec-stats.open.md#L19-L26), [speckit.spec-stats.not-green.md](.specify/extensions/spec-stats/commands/speckit.spec-stats.not-green.md#L18-L24), [README.md](.specify/extensions/spec-stats/README.md#L165-L175)

## The `runs` Command: The Only Executor

`runs` is the one command that touches your project's test tooling, and it is intentionally paranoid about it. It reads the **verified full-suite command** from `.specify/memory/tdd-profile.md`; if that file is absent it stops and tells you to run `/speckit.tdd.setup` rather than guessing a command. For each selected spec it runs the suite inside that spec's directory, captures pass/fail, duration in milliseconds, and the last five lines of output, then appends a bounded record to `.specify/stats/runs.json` (trimmed to `runs_history_limit`, default 50). The `--dry-run` flag prints what *would* run without executing anything.

```mermaid
flowchart LR
    A["runs --all / <spec> / (active)"] --> B{"tdd-profile.md<br/>has suite command?"}
    B -- No --> C["Stop: run /speckit.tdd.setup"]
    B -- Yes --> D["Execute suite in each spec dir"]
    D --> E["Capture status, ms, tail"]
    E --> F["Append to runs.json<br/>(bounded history)"]
```

Target selection is consistent across `runs` and `reconcile`: `--all` selects every spec directory; explicit spec IDs select those; otherwise the engine falls back to the active feature in `.specify/feature.json`.

Sources: [spec-stats.mjs](.specify/extensions/spec-stats/scripts/spec-stats.mjs#L556-L601), [spec-stats.mjs](.specify/extensions/spec-stats/scripts/spec-stats.mjs#L684-L698), [speckit.spec-stats.runs.md](.specify/extensions/spec-stats/commands/speckit.spec-stats.runs.md#L29-L35)

## Reconcile: Fixing Stale Checkboxes

`reconcile` closes the gap between "work that got done" and "boxes that got ticked." For each unchecked task it applies two strategies in order. **Behavior-based**: if the task carries behavior markers like `[A1]` or `[U8]` and all of those behaviors are `DONE` in `tdd/test-list.md`, the box is checked. **File-existence-based**: if a task has no behavior markers but references a file path (backtick-quoted or a bare `lib/…`, `test/…` path) that exists, the box is checked. Anything it cannot verify is reported as "needs manual check."

The command is built to be safe: it only ever changes `[ ]` to `[x]` (never unchecks), preserves the rest of each line, is idempotent, and supports `--dry-run` to preview. This makes it the natural companion to the dashboard — run `reconcile` first so the `report` reflects reality, then re-scan.

Sources: [spec-stats.mjs](.specify/extensions/spec-stats/scripts/spec-stats.mjs#L390-L512), [speckit.spec-stats.reconcile.md](.specify/extensions/spec-stats/commands/speckit.spec-stats.reconcile.md#L11-L24), [CHANGELOG.md](.specify/extensions/spec-stats/CHANGELOG.md#L3-L5)

## Configuration and Output Layout

Behavior is controlled by an optional `spec-stats-config.yml` copied from the template on install. Every key has a built-in default in the engine, so the config file is entirely optional — the parser reads simple `key: value` lines and coerces booleans and integers.

| Config key | Default | Effect |
|-----------|---------|--------|
| `output_path` | `.specify/stats/SPEC-STATS.md` | dashboard markdown target |
| `specs_dir` | `specs` | root of the spec tree |
| `sort_by` | `number` | at-a-glance ordering |
| `include_bugs` / `include_chores` / `include_tupec` | `true` | optional sections |
| `use_git` | `true` | git log for last-updated |
| `stale_after_days` | `14` | stale threshold for `open` |
| `runs_history_limit` | `50` | max records in `runs.json` |
| `emoji` | `true` | emoji in output (disable for CI) |

The engine writes three files under `.specify/stats/`: the human-readable `SPEC-STATS.md`, a machine-readable `stats.json` snapshot, and the bounded `runs.json` history. The `report` command's `--json` flag prints the snapshot to stdout without writing files, and `--render --in <stats.json>` re-renders markdown from an existing snapshot without re-scanning.

Sources: [config-template.yml](.specify/extensions/spec-stats/config-template.yml#L1-L37), [spec-stats.mjs](.specify/extensions/spec-stats/scripts/spec-stats.mjs#L30-L60), [README.md](.specify/extensions/spec-stats/README.md#L283-L290)

## Where to Go Next

Now that you understand how the portfolio dashboard and health views are produced, the natural next steps are to see how the artifacts being scanned are created, and how the whole extension set is wired together:

- [The Specification-to-Implementation Lifecycle and Artifact Layout](13-the-specification-to-implementation-lifecycle-and-artifact-layout) — the origin of the `specs/*/` folders that spec-stats reads.
- [Red-Green-Refactor Loop and Verification Evidence](15-red-green-refactor-loop-and-verification-evidence) — how `tdd/test-list.md` and `cycle-log.md` (the evidence behind health) are produced.
- [Extension Registry, Hook Chains, and Skill Mirroring](14-extension-registry-hook-chains-and-skill-mirroring) — how spec-stats is registered in `extensions.yml` and mirrored into agent skill files.
- [Mono-Version Policy and the Publish Branch Pipeline](17-mono-version-policy-and-the-publish-branch-pipeline) — how the release process versions these extensions.