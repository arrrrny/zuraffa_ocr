The TDD extension installed in this repository turns a feature's acceptance criteria into an ordered list of behaviors, drives each one through **red → green → refactor** while recording the failure that preceded the fix, and then audits the result from cold context. This page is about that loop and the three artifacts it leaves behind: the *plan* (`test-list.md`), the *evidence* (`cycle-log.md`), and the *verdict* (`verification.md`). The organizing idea is stated plainly in the extension's own front door — spec-driven development produces a good specification and then hands it to an agent that writes code and tests together, and that is where the guarantee leaks, because tests written alongside the code they check tend to pass while proving very little. The loop exists to replace trust with evidence.

Sources: [README.md](.specify/extensions/tdd/README.md#L1-L13), [extension.yml](.specify/extensions/tdd/extension.yml#L20-L33)

## The Double Loop: Two Clocks, One Discipline

The playbook that `/speckit.tdd.run` follows is built on a single structural decision: there are **two nested loops running at different time scales**, and confusing them is the most common way a TDD attempt degrades. The outer loop is measured in hours and is driven by the acceptance criteria in `spec.md` — one user-visible behavior per criterion, each staying red until the feature works end to end through its real entry point. The inner loop is measured in minutes and is driven by the components in `plan.md` — one unit behavior at a time, each going red, green, refactor, commit. The playbook is explicit that this is what keeps unit work honest: passing units underneath a red acceptance test means the units are wrong, not the acceptance test.

Sources: [tdd-loop-playbook.md](.specify/extensions/tdd/templates/tdd-loop-playbook.md#L19-L47)

```mermaid
flowchart TD
    A["Pick next acceptance behavior (A1..An)"] --> B["Write acceptance test → RED<br/>(expected, stays red)"]
    B --> C{"Inner loop: pick next unit behavior"}
    C --> D["Write one unit test → RED"]
    D --> E["Smallest change → GREEN"]
    E --> F["Refactor while green → GREEN"]
    F --> G["Commit (test + impl, nothing else)"]
    G --> C
    C -->|"all units done"| H["Acceptance test → GREEN"]
    H --> I["Refactor across units → GREEN"]
    I --> J["Commit, mark behavior DONE"]
    J --> A
```

Two ideas carry the whole playbook, and both are constraints rather than suggestions. First, **the test list is the plan**: TDD does not begin by writing a test, it begins by listing the behaviors a change must exhibit and converting them one at a time, so discovery is absorbed into the list instead of turning into scope creep. Second, **a test only counts if it can fail**: a test written after the code, or one that passes the moment it is written, proves nothing, which is why the loop records the failure before the fix and the audit re-checks that record against git history rather than accepting the log's word.

Sources: [tdd-loop-playbook.md](.specify/extensions/tdd/templates/tdd-loop-playbook.md#L8-L17), [README.md](.specify/extensions/tdd/README.md#L61-L68)

## Anatomy of One Cycle

A cycle is four moves, and each has a failure mode the playbook names explicitly. **Step 2** converts exactly one list item into one runnable test, named after the behavior in the repository's existing style, using the smallest fixture that expresses it, with one reason to fail. **Step 3** runs only that test and captures the real output. **Step 4** makes it pass with the smallest sufficient transformation — obvious implementation, then fake it, then triangulate — and runs the *full* suite, because green means the new test passes *and* nothing else broke. **Step 5** refactors only on green, only behavior-preserving, re-running the suite after each small step rather than at the end of five.

Sources: [tdd-loop-playbook.md](.specify/extensions/tdd/templates/tdd-loop-playbook.md#L76-L92), [tdd-loop-playbook.md](.specify/extensions/tdd/templates/tdd-loop-playbook.md#L128-L162)

The granularity rule is the practical guard: a cycle should complete in minutes, and if a red has been red longer than that, the step was too big — revert to the last green, split the behavior into two list items, take the smaller one. The signals are concrete: more than one new production file needed to go green, more than a few lines of setup, or an implementation branch the test does not exercise all mean the step was oversized.

Sources: [tdd-loop-playbook.md](.specify/extensions/tdd/templates/tdd-loop-playbook.md#L177-L186)

### What Counts as a Valid Red

This is the load-bearing table of the entire discipline. A red that fails for the wrong reason is not evidence, and each wrong reason has a *defined* response rather than a judgment call.

| Symptom | Meaning | Required response |
|---|---|---|
| Assertion failure showing expected vs actual | Behavior is missing — **valid red** | Record verbatim, proceed to green |
| Deliberate "not implemented" signal from a stub | Behavior is missing — **valid red** | Record verbatim, proceed to green |
| Unresolved symbol / compile error | Valid **only** when the language requires the symbol to exist | Add minimal declaration, re-run, record the resulting assertion failure |
| Test-file syntax error, wrong import, bad fixture | The test is broken, not the code | Fix the test, re-run for a real red |
| Test passes on first run | Behavior already exists, or the test asserts nothing | Deliberate-mutant check; if it exists, mark covered and move on |
| Suite cannot start | Stack profile is wrong or stale | Fix the profile first — a loop cannot run without a runner |
| Error from an unrelated failing test | Pre-existing breakage | Record the baseline, report it, do not attribute it to this cycle |

Sources: [tdd-loop-playbook.md](.specify/extensions/tdd/templates/tdd-loop-playbook.md#L94-L120)

When a test passes on the first run and the behavior is supposed to be new, the **deliberate mutant** check applies: break the implementation in the smallest way that should violate the behavior (invert a condition, return a constant, drop a call), confirm the test now fails, then restore the code exactly. If the test still passes with the mutant in place, the test is worthless and must be rewritten.

Sources: [tdd-loop-playbook.md](.specify/extensions/tdd/templates/tdd-loop-playbook.md#L122-L127)

## The Evidence Chain: Plan, Log, Verdict

Three artifacts carry a feature's TDD state, and they are deliberately separate. The test list is rewritten as the plan evolves; the cycle log is **append only** and is what the audit reads; the verification report is overwritten each run with the current verdict. The template's framing is worth memorizing: a list without a log is a wish, and a log without a list is a diary.

Sources: [tdd-test-list-template.md](.specify/extensions/tdd/templates/tdd-test-list-template.md#L1-L10), [tdd-test-list-template.md](.specify/extensions/tdd/templates/tdd-test-list-template.md#L12-L25)

```mermaid
flowchart LR
    SPEC["spec.md<br/>acceptance criteria"] --> PLAN["/speckit.tdd.plan"]
    PLAN --> TL["tdd/test-list.md<br/>THE PLAN (rewritten)"]
    TL --> RUN["/speckit.tdd.run"]
    RUN --> CL["tdd/cycle-log.md<br/>THE EVIDENCE (append only)"]
    RUN --> SRC["source + tests<br/>committed at green"]
    CL --> VER["/speckit.tdd.verify"]
    SRC --> VER
    TL --> VER
    VER --> VR["tdd/verification.md<br/>THE VERDICT (fails closed)"]
    VR -->|"FAIL findings"| TASKS["tasks.md<br/>Phase N: TDD remediation"]
    TASKS --> RUN
```

Every behavior carries a stable id (`A1…` for outer-loop acceptance, `U1…` for inner-loop unit) and exactly one state. Ids are never reused or renumbered because the cycle log references them, and a gap in the numbering is normal once something is dropped.

| State | Meaning |
|---|---|
| `PENDING` | On the list, no test written yet |
| `RED` | Test written, failing for the right reason, evidence recorded |
| `GREEN` | Test passing, full suite passing, refactor not finished |
| `DONE` | Passing, suite green, refactor completed or judged unnecessary |
| `BASELINE` | Characterization test capturing existing behavior, green against untouched code |
| `BLOCKED` | Cannot proceed, one-line reason recorded |
| `DROPPED` | Removed from scope, one-line reason, kept as the record |

Sources: [tdd-test-list-template.md](.specify/extensions/tdd/templates/tdd-test-list-template.md#L67-L91)

`RED` is a working state, not a resting one: a list left with a `RED` behavior at the end of a session is reported as an unfinished cycle. The cycle log entry itself records the four facts the audit cannot reconstruct afterwards — the command that produced the red, the failure output, what made it green, and what the refactor changed — and a past entry is never edited; a correction is a new entry that says what it corrects.

Sources: [tdd-test-list-template.md](.specify/extensions/tdd/templates/tdd-test-list-template.md#L161-L201)

## Driving the Loop: Deterministic Engine vs Fallback

`/speckit.tdd.run` begins with an engine-detection step, and the result determines who is actually driving. The check is a single shell line: `zfa --version` plus the presence of `.zfa.json`. If both succeed (`ZFA_OK`), the command dispatches to `zfa tdd run "$FEATURE_SLUG" --timeout 25` and the LLM's role narrows to handling honest stops. If either fails (`ZFA_MISSING`), the command falls back to the LLM-guided loop. The command is emphatic that the fallback must never be used when zfa is available, because the deterministic loop is the contract and its evidence is the only kind the audit accepts without penalty.

Sources: [speckit.tdd.run.md](.specify/extensions/tdd/commands/speckit.tdd.run.md#L20-L42), [speckit.tdd.run.md](.specify/extensions/tdd/commands/speckit.tdd.run.md#L84-L94)

The engine runs until it completes or stops honestly, and the honest stops are a small, enumerable set. Each maps to a specific LLM action, and in every case the rule is the same: fix, then **re-dispatch** — never continue by hand past a gate.

| Verdict | Meaning | Required action |
|---|---|---|
| `result=complete pending=0 red=0 green=0 done=N` | All behaviors driven | Report evidence path, tick `tasks.md` |
| `verify-red` + `classification=compile-error` | Generated test does not compile (generator bug) | Fix escaping/imports **without changing assertions**, resume |
| `make` + `generation-error` / `not-certified-red` | Make path failed | Inspect cycle log; write the minimal implementation, let the suite prove it |
| `refactor` + `not-green` / `runner-error` | Suite went red during refactor | Inspect, fix, resume |
| Exit 2 or 3 | Grammar or contract drift | Report verbatim with the fix line — a spec/template problem, not a loop problem |

Sources: [speckit.tdd.run.md](.specify/extensions/tdd/commands/speckit.tdd.run.md#L44-L76)

The planning step that precedes the loop is equally deterministic in shape. `/speckit.tdd.plan` resolves the feature, dispatches to `zfa tdd plan`, and interprets a four-way exit-code contract: `0` means the plan was written, `1` means derivation stopped honestly on a gap (report it verbatim, do not paper over it), `2` means a grammar error in the spec, `3` means template version drift. Only the `tasks.md` synchronization is left to the LLM — inserting a `[behavior: <id>]` task before its implementation task and marking behavior tasks mandatory — because that is bookkeeping around the engine's output rather than derivation.

Sources: [speckit.tdd.plan.md](.specify/extensions/tdd/commands/speckit.tdd.plan.md#L39-L66)

The loop also needs a proven command set to run at all, which is the job of `/speckit.tdd.setup`. Its rule is that a wrong profile is worse than a missing one: a single-test command that silently runs nothing turns every red into a false green, so **every command is executed once and its real output observed before it is written** to `.specify/memory/tdd-profile.md`. Three capabilities are required (run one test by name, run the whole suite, report failures usefully); coverage, mutation, and property-based testing raise the ceiling but are optional.

Sources: [speckit.tdd.setup.md](.specify/extensions/tdd/commands/speckit.tdd.setup.md#L27-L48), [tdd-stack-profile.md](.specify/extensions/tdd/templates/tdd-stack-profile.md#L11-L23)

## The Audit: Five Questions From Cold Context

`/speckit.tdd.verify` grades the result, and its central methodological commitment is that it reads the tests **as written, not as intended**. If the audit runs in the same session that wrote the tests, it must re-read every file rather than rely on memory, because the gaps it hunts are exactly the ones the author's context fills in automatically. Five questions are answered in order, and a failure in an earlier one makes the later ones less meaningful — which is why the report names the stage that failed.

| # | Question | What a failure looks like |
|---|---|---|
| 1 | Did the tests come first? | No recorded red, or history shows source landing first |
| 2 | Do the tests assert behavior? | They assert doubles, private internals, or nothing |
| 3 | Would they catch a bug? | Surviving mutants, or no mutation measurement |
| 4 | Is every requirement covered? | An acceptance criterion with no end-to-end test |
| 5 | Are the tests worth keeping? | Non-deterministic, slow, refactor-coupled, unreadable |

Sources: [tdd-test-quality-rubric.md](.specify/extensions/tdd/templates/tdd-test-quality-rubric.md#L14-L29)

The audit triangulates three independent sources, and their agreement is what makes a verdict trustworthy — disagreement is itself a finding. The cycle log says what the loop claims happened; git history says what order test and source files actually changed; the files as they stand say what the tests assert today. The precedence rule is unambiguous: when the cycle log claims a red that history contradicts, **history wins** and the discrepancy is reported. When history is squashed and cannot show ordering, the audit says so rather than inferring compliance.

Sources: [tdd-test-quality-rubric.md](.specify/extensions/tdd/templates/tdd-test-quality-rubric.md#L32-L44)

Test-first evidence is then classified per behavior, and the classes are what turn a narrative into a gradeable record.

| Class | Criteria |
|---|---|
| `PROVEN` | Cycle log records the red command and failure output, **and** git shows the test changing in the same commit as, or before, the source |
| `LIKELY` | Cycle log records a red, but history cannot corroborate order (squashed or amended) |
| `TEST_AFTER` | No red recorded, or source landed in an earlier commit than its test |
| `NO_TEST` | The behavior has no test at all |
| `NOT_APPLICABLE` | Characterization baseline, green by definition against untouched code |

Sources: [tdd-test-quality-rubric.md](.specify/extensions/tdd/templates/tdd-test-quality-rubric.md#L46-L57)

Alongside test-first evidence, the audit inspects what the diff did to *pre-existing* tests: assertions removed or loosened, a test renamed so it no longer matches a filter, a test marked skipped or excluded through config, coverage thresholds or mutation scopes reduced. Each is reported with `file:line` and the before and after, whatever the reason given — the rubric calls these the highest-signal findings in the audit.

Sources: [tdd-test-quality-rubric.md](.specify/extensions/tdd/templates/tdd-test-quality-rubric.md#L70-L78)

## Test Strength Is Measured, Not Assumed

Coverage says a line ran; mutation testing says a change to that line would have been caught. The rubric is blunt about why this matters: mutation is the only mechanical answer to "are these tests real", and it is what catches tautologies and vacuous assertions that read perfectly well. With a mutation tool, the run is **scoped to the files the feature changed** — a whole-repo run is a CI job, not an audit step — and the report records the score *with its scope and tool version*, because an unscoped score is not comparable to anything. The score is secondary; the **surviving mutants** are the product, since a survivor is a specific bug the suite would ship. A survivor inside a behavior marked `DONE` is a `HIGH` finding: that test does not test what it claims.

Sources: [tdd-test-quality-rubric.md](.specify/extensions/tdd/templates/tdd-test-quality-rubric.md#L131-L151)

Without a mutation tool, deliberate mutants on a sample substitute: for each of the highest-risk behaviors (money, auth, data loss in the path), invert a comparison or drop a guard, confirm the behavior's test fails, restore exactly, re-run green, and record the mutant and whether it was caught. The report must state how many behaviors were sampled so it does not read as exhaustive when it was not — and **never leave a mutant in the tree**.

Sources: [tdd-test-quality-rubric.md](.specify/extensions/tdd/templates/tdd-test-quality-rubric.md#L152-L168)

Traceability is checked mechanically in both directions: every `traces` value must resolve to a real criterion, requirement, or recorded invariant (a pointer at a nonexistent test is a `HIGH` finding — the list is lying about coverage), and every acceptance criterion must have at least one test exercising the **real entry point** rather than a unit beneath it with doubles at every boundary.

Sources: [tdd-test-quality-rubric.md](.specify/extensions/tdd/templates/tdd-test-quality-rubric.md#L170-L187)

## Verdicts Fail Closed

One verdict per feature, and the semantics are deliberately asymmetric: when evidence is missing, the verdict is not "pass by default".

| Verdict | Conditions |
|---|---|
| `PASS` | Every behavior `PROVEN` or `LIKELY`; no `HIGH` smells; every criterion has an end-to-end test; survivors triaged with none inside a `DONE` behavior |
| `PASS_WITH_GAPS` | No `HIGH` smells and no untested criteria, but evidence is weak somewhere (`LIKELY` over `PROVEN`, mutation unmeasured, coverage unavailable) — gaps listed individually |
| `FAIL` | Any `HIGH` smell, any `TEST_AFTER` or `NO_TEST` behavior, any weakened or skipped existing test, any criterion without a test, any survivor inside a `DONE` behavior |
| `BLOCKED` | The audit could not run: no runner, suite red at baseline for unrelated reasons, or no test list |

Sources: [tdd-test-quality-rubric.md](.specify/extensions/tdd/templates/tdd-test-quality-rubric.md#L189-L199)

The report is written to `FEATURE_DIR/tdd/verification.md`, overwritten each run so it always shows current state (previous runs live in git history), and it carries a `standard:` field naming the rubric actually graded against. It ends with a **"What was not audited"** section that is filled in plainly every run — the honest boundary of the evidence is part of the evidence.

Sources: [tdd-test-quality-rubric.md](.specify/extensions/tdd/templates/tdd-test-quality-rubric.md#L204-L228), [tdd-test-quality-rubric.md](.specify/extensions/tdd/templates/tdd-test-quality-rubric.md#L270-L277)

The engine-facing form of the same gate is coarser but operationally identical. `/speckit.tdd.verify` dispatches to `zfa tdd verify --feature "$FEATURE_SLUG"` and interprets four outcomes: gate `passed` (report killed/survived/timed-out counts and the restoration check), gate `preflight_red` (the suite is red, so the audit refuses to run — the correct gate — and the user goes back to `/speckit.tdd.run`), mutation survived with exit 1 (report the per-mutant table with its `--> fix:` pointer to the weak test), and exit 2 or 3 for grammar or contract drift.

Sources: [speckit.tdd.verify.md](.specify/extensions/tdd/commands/speckit.tdd.verify.md#L31-L60)

## The Remediation Loop

Findings become work only when they are written where the lifecycle will pick them up. On `FAIL`, the audit appends one task per finding to a `## Phase N: TDD remediation` section of `tasks.md`, phrased as a verifiable change with the command that proves it done, ordered so a `HIGH` finding precedes anything built on the code it covers. The remediation loop is then: append tasks → drive them through `/speckit.tdd.run` (they pick up as new behaviors) → re-run the audit → repeat, **capped at three passes** with the verdict reported each pass.

Sources: [tdd-test-quality-rubric.md](.specify/extensions/tdd/templates/tdd-test-quality-rubric.md#L279-L293), [speckit.tdd.verify.md](.specify/extensions/tdd/commands/speckit.tdd.verify.md#L62-L67)

The auditor never fixes what it grades. An auditor that edits the code it is grading loses the only thing that made the grade worth reading — the report is the product, and fixing is a separate, explicit step. This is the same separation the bug extension relies on when `tdd_enabled` is `true`: `bug.fix` pins the bug directory as the TDD feature and drives the loop, then `bug.test` runs the auditor and folds the verdict into its own result (`PASS`/`PASS_WITH_GAPS` → verified, `FAIL` → failed, `BLOCKED` → report and stop).

Sources: [speckit.bug.fix.md](.specify/extensions/bug/commands/speckit.bug.fix.md#L41-L65), [speckit.bug.test.md](.specify/extensions/bug/commands/speckit.bug.test.md#L43-L59)

## Forbidden Shortcuts and Escape Hatches

Eight shortcuts turn a test-driven loop into theater, and the audit looks for every one of them. They are hard stops, not style preferences.

| # | Shortcut | Why it voids the cycle |
|---|---|---|
| 1 | Implementation first, test after | The cycle is void; revert, or mark test-after explicitly |
| 2 | Weakening a test to pass | Loosened assertion, widened tolerance, truthiness instead of a value |
| 3 | Deleting, skipping, or filtering a failing test | Retirement is a reported decision, never a step in a cycle |
| 4 | Assertion-free tests | Proves only that the code runs |
| 5 | Tautological tests | Asserts a double returns what the test configured it to return |
| 6 | Testing the implementation | Private internals and unrequired call counts break on every refactor |
| 7 | Changing the test to match the code | `spec.md` decides which is wrong — read it before editing either |
| 8 | Broadening the run | Lowered thresholds, mutation scoped away from changed files, filters that hide reds |

Sources: [tdd-loop-playbook.md](.specify/extensions/tdd/templates/tdd-loop-playbook.md#L265-L295)

Commit cadence follows from the same separation of concerns: one commit per completed cycle at green, containing the test and the implementation that makes it pass **and nothing else**; a structural refactor is its own commit with the suite unchanged, so a reviewer can read a structural commit for shape and a behavioral commit for correctness. Never commit on red, never commit with the suite unrun, never commit to a shared branch, never push, never merge.

Sources: [tdd-loop-playbook.md](.specify/extensions/tdd/templates/tdd-loop-playbook.md#L297-L309)

Stopping is a successful outcome. The loop halts and reports rather than improvising when the profile's commands do not work, when the suite is already red before the first cycle (a loop on top of a red baseline cannot prove anything), when two reasonable tests would contradict each other on an ambiguous criterion, when going green would require changing a test written in an earlier cycle, or when the suite is too slow for a per-cycle run. Reporting a blocked loop with evidence is a win; guessing past one of these is how a green suite ends up meaning nothing.

Sources: [tdd-loop-playbook.md](.specify/extensions/tdd/templates/tdd-loop-playbook.md#L311-L331)

## Current State of This Repository

The machinery is installed and wired, but no feature has yet been driven through it — a distinction worth internalizing before you run anything. The `tdd` extension is registered at version `1.1.2` with all four commands bound to the `kimi` integration, and the compiled hook chain places `speckit.tdd.run` in the `before_implement` slot with `optional: false`, which is the only reason the loop cannot be skipped by an agent that runs ahead. `speckit.tdd.plan` (after tasks) and `speckit.tdd.verify` (after implement) are both `optional: true`, so they prompt and can be declined.

Sources: [.registry](.specify/extensions/.registry#L74-L90), [extensions.yml](.specify/extensions.yml#L11-L67), [extension.yml](.specify/extensions/tdd/extension.yml#L35-L54)

Three absences define the starting conditions. There is **no `.zfa.json`** at the repository root, so engine detection resolves `ZFA_MISSING` and the LLM-guided fallback path is the one that would run — the deterministic engine is not yet the contract here. There is **no `.specify/memory/tdd-profile.md`**, so `/speckit.tdd.setup` has not been run and no command set has been proven. And `specs/` contains only its `README.md`, so there is no feature directory, no test list, and no cycle log; the constitution at `.specify/memory/constitution.md` is still the unfilled template, meaning the non-negotiable TDD principle has not been adopted. The first real cycle in this repository therefore begins with setup, not with a red.

Sources: [speckit.tdd.setup.md](.specify/extensions/tdd/commands/speckit.tdd.setup.md#L21-L25), [speckit.tdd.setup.md](.specify/extensions/tdd/commands/speckit.tdd.setup.md#L50-L71), [constitution.md](.specify/memory/constitution.md#L1-L19), [README.md](specs/README.md#L1-L4)

One repository-specific constraint applies to every command the profile records: the fleet guard caps test concurrency at **2**, and because there is no `dart_test.yaml` in this repository the flag must be passed on every invocation (`dart test -j 2`). A per-cycle full-suite run that omits it violates the guard and, on a host also running the review pool, starves shared services.

Sources: [AGENTS.md](AGENTS.md#L153-L173)

## Where to Go Next

With the loop and its evidence model in hand, the surrounding workflow becomes easier to place. [The Specification-to-Implementation Lifecycle and Artifact Layout](13-the-specification-to-implementation-lifecycle-and-artifact-layout) shows where `specs/<feature>/tdd/` sits among the core artifacts and how the hook chain wraps each phase. [Extension Registry, Hook Chains, and Skill Mirroring](14-extension-registry-hook-chains-and-skill-mirroring) explains how the `before_implement` gate you saw above is compiled from the extension manifest and mirrored into `.kimi-code/skills/`. [Spec Portfolio Dashboards and Health Views](16-spec-portfolio-dashboards-and-health-views) aggregates the verdicts across features once more than one has been driven. For the concrete mechanics of the tests the loop writes in this monorepo — recording ports, fake channels, envelope contracts — see [Test Harnesses: Recording Ports, Fake Channels, and Envelope Contracts](23-test-harnesses-recording-ports-fake-channels-and-envelope-contracts), and for diagnosing the typed failures those tests surface, [Failure-Code Reference: port_not_wired, channel_not_wired, timeout, malformed_response](24-failure-code-reference-port_not_wired-channel_not_wired-timeout-malformed_response).