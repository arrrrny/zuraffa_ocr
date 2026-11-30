Two guardrails keep a shared build host healthy when many automated tasks run at once: **every unit of work gets its own throwaway clone under `/tmp`**, and **test fan-out is capped at 2**. This page explains both rules from first principles — what problem each one solves, the exact commands and paths the fleet uses, and how the two fit together — so a beginner can follow them without guessing. The rules are fleet-wide and non-negotiable; this page is the plain-language tour of the two blocks that encode them in this repository's `AGENTS.md`.

Sources: [AGENTS.md](AGENTS.md#L135-L173)

## The Problem: One Host, Many Concurrent Tasks

The repository is worked on by an automated pipeline (the "forklift pool") that mints and runs many tasks in parallel on a single machine. Two failure modes appear the moment more than one task touches the same checkout or the same test runner at full speed. First, if two tasks share one working directory, their edits and Git state collide — one task's half-finished change contaminates another's. Second, an un-throttled test run can saturate the host: the rule records a real incident where a single uncapped `flutter test` fan drove the shared machine to **load 260**, starving the services the pool depends on. Isolation and a concurrency cap are the two structural answers to those two collisions.

Sources: [AGENTS.md](AGENTS.md#L153-L158)

The diagram below shows the mental model: many tasks, each in its own ephemeral clone, all feeding a test runner that is deliberately throttled so the host stays alive.

```mermaid
flowchart LR
    subgraph Host["Shared Build Host"]
        direction TB
        T1["Task A"]
        T2["Task B"]
        T3["Task C"]
        C1["/tmp/issue-12"]
        C2["/tmp/fix-pr-7"]
        C3["/tmp/review-pr-9"]
        RUN["Test runner<br/>concurrency = 2"]
        T1 --> C1
        T2 --> C2
        T3 --> C3
        C1 --> RUN
        C2 --> RUN
        C3 --> RUN
    end
```

## Rule One: Work in an Ephemeral `/tmp` Clone

The first guardrail is a location rule. **Every piece of work on a PR or an issue happens in its own clone under `/tmp`, and that clone dies with the task.** The canonical command is a plain `git clone` into a `/tmp` path named after what the task is doing:

```bash
git clone https://github.com/<owner>/<repo>.git /tmp/<repo>-<pr-or-issue>
```

The clone is *ephemeral* by design: it exists only for the lifetime of the task and is removed when the task settles. Because each task owns its own directory, no two tasks ever share Git state, working-tree edits, or build artifacts. This is what makes parallel work on one host safe.

Sources: [AGENTS.md](AGENTS.md#L135-L143)

The pool's own lanes already follow this convention, minting clones with predictable names and deleting them when the task reaches a terminal state. The table below lists the lane-to-clone mapping the rule documents.

| Pool lane | Clone path pattern | Purpose |
| --------- | ------------------ | ------- |
| Fix a PR | `/tmp/fix-pr-<n>` | Apply review fixes onto a PR branch |
| Review a PR | `/tmp/review-pr-<n>` | Automated review of a PR |
| Work an issue | `/tmp/issue-<n>` | Implement work for an issue |

Sources: [AGENTS.md](AGENTS.md#L148-L150)

## Why Not `~/Developer` or the Forklift Checkout

The rule is emphatic about *where not* to clone, and the reasons are practical rather than stylistic. **Never clone into `~/Developer`, and never clone into the forklift checkout.** Two concrete hazards are called out. Cloning into `~/Developer` produces a checkout that is indistinguishable from the primary developer checkout, so a stray clone silently becomes "the" repo and later work lands in the wrong place. Cloning into the forklift checkout — using a bare repo slug as the target — is how a nested checkout ends up *inside* the repo root, corrupting the tree the pool itself runs from.

Sources: [AGENTS.md](AGENTS.md#L144-L150)

The distinction is worth internalizing for a beginner: the safety of the whole scheme rests on the clone being both **isolated** (its own directory) and **disposable** (removed with the task). A clone in `~/Developer` violates the first property; a clone left behind after a task violates the second.

Sources: [AGENTS.md](AGENTS.md#L136-L150)

## Rule Two: Cap Test Concurrency at 2

The second guardrail throttles the test runner. **Cap test concurrency at 2** — the rule pins this to a specific incident in which an uncapped `flutter test` fan starved the shared host's services (load 260; recorded as `arrrrny/forklift#176`). The number 2 is not a tuning suggestion; it is the fleet ceiling for any host that also runs the forklift pool.

Sources: [AGENTS.md](AGENTS.md#L153-L157)

Because the cap protects a *shared* host, the rule adds a hard boundary: **never raise the number on a host that also runs the forklift pool.** Raising it locally on an isolated machine is a different situation, but the moment the pool shares the host, 2 is the limit.

Sources: [AGENTS.md](AGENTS.md#L169-L172)

## The Config-Knob Trap: Why the Flag Is the Only Lever

A subtle but critical detail trips up beginners: **there is no config-file knob for `flutter test`.** The rule explains that `flutter test` ignores `dart_test.yaml` entirely — its only test-config file is `flutter_test_config.dart`, which is an *execution hook*, not a settings file. That means the concurrency flag is the only lever, and it must be passed **every time**. The table below contrasts the two runners so the difference is unambiguous.

| Runner | Reads `dart_test.yaml`? | How to cap concurrency |
| ------ | ----------------------- | ---------------------- |
| `flutter test` | No (only `flutter_test_config.dart`, an execution hook) | `--concurrency=2` flag, every invocation |
| `dart test` | Yes (`concurrency: 2` becomes the default) | `-j 2` flag; pass it anyway when overriding |

Sources: [AGENTS.md](AGENTS.md#L159-L172)

The practical consequence: even if a repo's `dart_test.yaml` already carries `concurrency: 2` (so `dart test` defaults to it), you still pass the flag explicitly whenever you override, and you never rely on a config file to protect a `flutter test` run. This repository ships no `dart_test.yaml`, so the flag is the operative control here.

Sources: [AGENTS.md](AGENTS.md#L169-L172)

## The Exact Commands

Both runners have a canonical invocation. Use these verbatim; the flag is the whole point.

```sh
flutter test --concurrency=2
dart test -j 2
```

The rule also notes that CI carries the same flags in `.github/workflows`, so the cap is enforced identically on the host and in automation — there is no environment where the number silently drifts upward.

Sources: [AGENTS.md](AGENTS.md#L164-L172)

## How the Two Guardrails Combine

The two rules are complementary: isolation prevents tasks from colliding on *files*, and the concurrency cap prevents them from colliding on *host resources*. The sequence below shows a single task's life from clone to cleanup, with the throttled runner as the shared chokepoint.

```mermaid
flowchart TD
    A["Task minted by the pool"] --> B["Clone into /tmp/<repo>-<pr-or-issue>"]
    B --> C["Do the work in the isolated clone"]
    C --> D["Run tests: flutter test --concurrency=2 / dart test -j 2"]
    D --> E{"Task settles?"}
    E -- "no" --> C
    E -- "yes" --> F["Clone removed with the task"]
```

Sources: [AGENTS.md](AGENTS.md#L135-L173)

## Quick Reference: Do and Don't

| Do | Don't |
| -- | ----- |
| Clone into `/tmp/<repo>-<pr-or-issue>` | Clone into `~/Developer` |
| Let the clone die with the task | Clone into the forklift checkout |
| Pass `--concurrency=2` / `-j 2` every run | Rely on `dart_test.yaml` to cap `flutter test` |
| Keep concurrency at 2 on a pool host | Raise the number on a shared host |

Sources: [AGENTS.md](AGENTS.md#L135-L173)

## Where This Sits in the Guardrails

These two rules are the operational floor beneath the rest of the collaboration model. The pool that mints the tasks, the review-and-merge chain, and the dependency-locking behavior are covered elsewhere; this page is specifically about the *isolation* and *throttle* that make running many of those tasks at once survivable. For the surrounding rules, see [Agent Rules of Engagement and the Misfire Protocol](20-agent-rules-of-engagement-and-the-misfire-protocol) and [Review Pool Orchestration and Dependency Locking](21-review-pool-orchestration-and-dependency-locking). To see the test harnesses that run under this cap, continue to [Test Harnesses: Recording Ports, Fake Channels, and Envelope Contracts](23-test-harnesses-recording-ports-fake-channels-and-envelope-contracts), and for running the suite offline in the first place, revisit [Running the Suite Offline with `dart test`](5-running-the-suite-offline-with-dart-test).