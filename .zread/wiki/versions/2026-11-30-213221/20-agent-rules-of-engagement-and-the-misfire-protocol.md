Every repository in the Zuraffa fleet is worked on by a mix of **AI agents** and **humans**, and both are bound by the same written contract. That contract lives in `AGENTS.md` at the repository root, and it is deliberately structured as a set of **hard, non-negotiable rules** rather than suggestions. This page explains the two things a newcomer must understand before touching the repo: the **fleet pointer** that tells an agent which rule file wins, and the **Misfire Protocol** — the mandatory four-step response to any test failure, compilation error, crash, or unexpected output. It also shows how these rules are *enforced* mechanically through hook chains and review gates, so that "engagement" is not just a document but an operational reality.

Sources: [AGENTS.md](AGENTS.md#L1-L37)

## The Fleet Pointer: Load the Fleet File First

Before any rule in the repository's `AGENTS.md` is applied, an agent must load a second file: `~/.agents/AGENTS.md`. This is the **fleet-level rules file** that every machine carries, synced from the single source of truth (`arrrrny/skills`) by a `sync-skills` job inside `kimi-code-update` that runs three times per day. The repository file is a *local* layer; the fleet file is the *global* layer, and the pointer block at the top of `AGENTS.md` establishes a clear precedence rule: where the two disagree, **the fleet file wins unless the local file is MORE restrictive for this repo**.

Sources: [AGENTS.md](AGENTS.md#L1-L16)

The reason for this two-layer design is that fleet-wide rules should be changed **once**, in the fleet file, rather than edited into every repository by hand. The pointer block names the four fleet-wide **HARD RULES** that the fleet file owns, and understanding them is the first step of engagement:

| Fleet HARD RULE | What it requires | Why it exists |
|---|---|---|
| **Skills-sync rule** | Every merge-PR task must check the repo's exposed skills — create or update them on exported-behavior changes — and auto-PR them to `arrrrny/skills` | Keeps the shared skill library in lockstep with shipped behavior |
| **English-only response rule** | All responses are written in English | Guarantees a single, auditable language across the fleet |
| **GitHub account spelling** | `arrrrny` = `a` + exactly 4 `r`'s + `ny` | Prevents misdirected issues and PRs to a look-alike account |
| **Machine bootstrap contract** | `arrrrny/scripts` + `arrrrny/skills` | Defines how a fresh machine is provisioned |

Sources: [AGENTS.md](AGENTS.md#L1-L16)

## The Misfire Protocol

The **Misfire Protocol** is the single most important rule in the repository, and `AGENTS.md` marks it as the **HARDCODED TOP RULE** that "takes precedence over all other rules." A *misfire* is any unexpected failure that occurs while an agent is working: a test failure, a compilation error, a runtime crash, or unexpected output. The protocol exists because the natural instinct — to rationalize a failure away, or to quietly patch around it — is exactly what the rule forbids: "Never skip a misfire or rationalize it away."

Sources: [AGENTS.md](AGENTS.md#L19-L37)

The protocol has two branches that differ only in *where* the misfire is reported. The distinction matters because a failure in the shared `zuraffa` framework is a fleet-level defect, while a failure in this repository is a local one. The flowchart below shows the decision an agent walks through on the very first misfire — note that the process **stops immediately** and does not continue until the report and workaround are in place.

```mermaid
flowchart TD
    A["Misfire detected<br/>(test fail, compile error,<br/>crash, unexpected output)"] --> B["STOP IMMEDIATELY<br/>on the first misfire"]
    B --> C{"Is it related<br/>to zuraffa?"}
    C -->|"Yes"| D["Report to arrrrny/zuraffa<br/>command + expected vs actual<br/>+ root cause"]
    C -->|"No (repo itself)"| E["Report to this repo's GitHub<br/>with full details"]
    D --> F["Continue with a workaround<br/>so the task passes"]
    E --> F
    F --> G["Add a code comment<br/>explaining the workaround"]
    G --> H["Resume work"]
```

The four steps are identical in shape across both branches, which is why the protocol is easy to remember even under pressure. The table below lays out the two variants side by side so a beginner can see that only the *destination* of the report changes.

| Step | Zuraffa-related misfire | Repo-related misfire |
|---|---|---|
| **1. Stop** | Stop immediately on the first misfire | Stop immediately on the first misfire |
| **2. Report** | File to `arrrrny/zuraffa` with the failed command, expected vs actual output, and root cause | File to this repo's GitHub with full details |
| **3. Workaround** | Continue with a workaround (skip the test, alternative approach, or mock) | Continue with a workaround |
| **4. Comment** | Add a code comment explaining the workaround, linking the zuraffa issue | Add a code comment explaining the workaround |

Sources: [AGENTS.md](AGENTS.md#L19-L37)

The subtlety a beginner should internalize is step 3: the protocol does **not** say "fix the bug." It says "continue with a workaround to make the task pass." The bug itself is reported and tracked; the agent's job is to keep moving without letting the failure block the whole task, and to leave a breadcrumb (the code comment) so the next person understands why the workaround exists.

## Enforcement: Hook Chains and Review Gates

Rules on paper are only as strong as their enforcement. In this repository, engagement is enforced **mechanically** through two mechanisms: the **hook chains** declared in `.specify/extensions.yml` and the **review gates** declared in the Spec Kit workflow. The hook chain is a list of `before_*` and `after_*` events, each bound to a command that the engine auto-executes (`auto_execute_hooks: true`). This means an agent cannot "forget" to branch, commit, or run the TDD loop — the engine fires the command at the right moment.

Sources: [.specify/extensions.yml](.specify/extensions.yml#L1-L57)

The most consequential hooks for engagement are the ones that fire **before** a phase begins, because they set up the preconditions the phase depends on. `before_specify` runs `speckit.git.feature` (create the feature branch), `before_implement` runs the TDD loop and an optional GYM gate, and `after_implement` runs `speckit.tdd.verify` to audit test discipline. The git extension's own README documents the full set of branch and commit hooks, and its feature skill enforces that the branch is created **once per feature** with a script-generated name.

Sources: [.specify/extensions.yml](.specify/extensions.yml#L11-L75), [.specify/extensions/git/README.md](.specify/extensions/git/README.md#L25-L46), [SKILL.md](.kimi-code/skills/speckit-git-feature/SKILL.md#L56-L75)

The second enforcement mechanism is the **review gate**. The Spec Kit workflow (`specify → plan → tasks → implement`) inserts a `type: gate` step after both `specify` and `plan`, each offering `approve`/`reject` options with `on_reject: abort`. A gate is a hard stop: the workflow cannot advance to planning until the spec is approved, and cannot generate tasks until the plan is approved. This is the in-band equivalent of the misfire protocol's "stop immediately" — the pipeline itself refuses to proceed on an unreviewed artifact.

Sources: [.specify/workflows/speckit/workflow.yml](.specify/workflows/speckit/workflow.yml#L42-L78)

| Enforcement layer | Mechanism | What it guarantees |
|---|---|---|
| **Fleet precedence** | Pointer block in `AGENTS.md` | Fleet rules win unless local is stricter |
| **Pre-phase hooks** | `before_specify`, `before_implement` in `extensions.yml` | Branch exists; TDD loop runs; GYM gate checked |
| **Post-phase hooks** | `after_implement` → `speckit.tdd.verify` | Test discipline is audited with written evidence |
| **Review gates** | `type: gate` steps in `workflow.yml` | No advance past an unreviewed spec or plan |
| **Misfire protocol** | Hardcoded top rule in `AGENTS.md` | Every failure is stopped, reported, worked around, commented |

Sources: [.specify/extensions.yml](.specify/extensions.yml#L1-L75), [.specify/workflows/speckit/workflow.yml](.specify/workflows/speckit/workflow.yml#L42-L78), [AGENTS.md](AGENTS.md#L19-L37)

## Where the Other Guardrails Live

The rules of engagement do not end at the misfire protocol. `AGENTS.md` also carries rules that govern **how** work is reviewed, **how** dependencies are declared, **where** clones live, and **how** concurrency is capped. Those are substantial enough that they are documented on their own pages, and a beginner should read them next rather than treating this page as the whole contract. The **pool-PR rule** (never merge a pull request yourself — the forklift pool owns the merge) and the **dependency rule** (waiting is a status called `locked`; declare `Depends on:` at issue time) are covered in depth on the review-pool page. The **`/tmp` clone rule** (never work in `~/Developer`) and the **test-concurrency cap of 2** are covered on the work-isolation page.

Sources: [AGENTS.md](AGENTS.md#L39-L173)

The dependency-bump rule — "publishing without a dependency bump is a no-op" — is a release-engineering concern and is documented with the rest of the publish pipeline. The unifying idea across all of these is that the repository treats agent behavior as a **governed system**: every rule has a home, every rule has an enforcement seam, and the misfire protocol sits at the top as the rule that overrides the rest.

Sources: [AGENTS.md](AGENTS.md#L175-L215)

## Where to Go Next

Now that you understand the rules of engagement and the misfire protocol, the natural next step is to see how the **review pipeline** that judges your pull requests actually works: [Review Pool Orchestration and Dependency Locking](21-review-pool-orchestration-and-dependency-locking) explains the forklift pool's three-task chain (`PR review → Apply review fixes → Merge PR`) and how the `locked` status models dependency waits. After that, [Work Isolation in Ephemeral Clones and Test Concurrency Caps](22-work-isolation-in-ephemeral-clones-and-test-concurrency-caps) covers the `/tmp` clone discipline and the concurrency cap of 2 that keeps the shared host healthy.

To understand the machinery that *fires* these rules — the hook registry, the extension mirroring into `.kimi-code/skills`, and the `before_*`/`after_*` chain — read [Extension Registry, Hook Chains, and Skill Mirroring](14-extension-registry-hook-chains-and-skill-mirroring). And to see the review gates and TDD verification in their full lifecycle context, continue with [The Specification-to-Implementation Lifecycle and Artifact Layout](13-the-specification-to-implementation-lifecycle-and-artifact-layout) and [Red-Green-Refactor Loop and Verification Evidence](15-red-green-refactor-loop-and-verification-evidence).