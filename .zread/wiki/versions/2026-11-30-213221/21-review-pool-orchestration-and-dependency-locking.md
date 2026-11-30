Every pull request in this ecosystem passes through a single automated reviewer, and every task that must wait for another is held by a structural lock rather than a retry loop. This page documents those two collaboration guardrails — the **forklift pool** that owns the review-to-merge chain, and the **dependency lock** that turns "wait for other work" into a first-class status. Both rules are codified as marked, non-negotiable blocks in the repository's agent contract, and both exist to remove human guesswork from the path between "PR opened" and "PR merged."

Sources: [AGENTS.md](AGENTS.md#L39-L45), [AGENTS.md](AGENTS.md#L83-L90)

## The Forklift Pool Owns the PR
The foundational rule is a prohibition: **never merge or close a pull request by hand.** Every PR in these repositories is reviewed by the **forklift pool** (`arrrrny/forklift`, the local PR-review pipeline), and the pool mints exactly three tasks that together form the only sanctioned route from an open PR to a merged one. This is not a suggestion layered on top of the workflow — it is the workflow. The bug and chore extensions deliberately stop at *opening* the PR (via `gh pr create` from the fix or chore branch) and hand off everything after that to the pool, so the boundary between "agent work" and "pool work" is the PR itself.

Sources: [AGENTS.md](AGENTS.md#L40-L45), [speckit.bug.pr.md](.specify/extensions/bug/commands/speckit.bug.pr.md#L57-L65), [speckit.chore.pr.md](.specify/extensions/chore/commands/speckit.chore.pr.md#L61-L68)

The three tasks are minted in a fixed order, and that ordering is the state machine the pool drives on your behalf:

```mermaid
flowchart LR
    A["PR opened<br/>(bug.pr / chore.pr)"] --> B["1. PR review<br/>&lt;repo&gt;#&lt;n&gt;"]
    B --> C["2. Apply review fixes<br/>&lt;repo&gt;#&lt;n&gt;"]
    C --> D["3. Merge PR<br/>&lt;repo&gt;#&lt;n&gt;"]
    D --> E["PR merged"]
    B -. posts actionable findings .-> A
    C -. pushes one fixes round .-> B
    D -. refuses while<br/>findings unaddressed .-> C
```

The first task, `PR review <repo>#<n>`, runs the automated review and posts its actionable findings directly on the PR. The second, `Apply review fixes <repo>#<n>`, performs exactly one fixes round and pushes it onto the PR's branch. The third, `Merge PR <repo>#<n>`, performs the merge and **refuses to proceed while reviewer findings are still unaddressed** — the merge is gated on the review actually being satisfied, not merely on the code looking complete.

Sources: [AGENTS.md](AGENTS.md#L46-L52)

## Why a Hand Merge Is a Race the Pipeline Cannot Win
The prohibition on manual merges is not about politeness; it is about a concrete failure mode the pool cannot recover from. A hand merge lands the code while findings are still open, which causes the pool's fixes task to be **killed by its closed-PR guard**. The dispatcher log records this as `…#<n> is closed — cancelled, no agent started`, and every finding the review posted is dropped with no owner. The result is not a completed review — it is a race condition in which the review's output is silently discarded. The rule is therefore absolute: never merge because a PR "looks finished."

Sources: [AGENTS.md](AGENTS.md#L54-L59)

## Read the Pool for State, Not the PR Page
Because the pool — not the GitHub PR page — is the source of truth, an agent that needs to know "where is this PR?" reads the pool's board. The board is exposed on loopback, IPv4-only (never `localhost`), and is queried by filtering the task list for the three review stages:

```bash
# the pool's board — loopback, IPv4-only (never `localhost`)
curl -s http://127.0.0.1:8888/tasks \
  | jq -r '.[] | select(.title | test("PR review|Apply review fixes|Merge PR")) \
          | [.title, .status, .id] | @tsv'
```

Each stage appears as one row, and the row's `status` field is the authoritative signal. An agent can simply poll this board until the `Merge PR <repo>#<n>` row reaches a terminal state — everything in between is the pool's responsibility, not the agent's.

Sources: [AGENTS.md](AGENTS.md#L61-L80)

The `status` column draws from a fixed vocabulary, and each value carries a distinct instruction for the reader:

| Status | Meaning | Agent action |
|--------|---------|--------------|
| `queued` | Waiting to be claimed onto a lane | Wait |
| `running` | An agent is actively on the task | Wait |
| `done` | Stage complete; `Merge PR … = done` means merged | Done |
| `failed` | The stage errored | Read `errorMessage`, fix the cause, let it requeue |
| `needsInput` | The pool needs a human decision | Provide input |
| `cancelled` | The task was cancelled (e.g. closed-PR guard) | PR was **not** reviewed-and-fixed; requeue |
| `paused` | Temporarily held | Wait |

A fixes row reading `failed` or `cancelled` is the signal that the PR was **not** reviewed-and-fixed. The recovery path is to read the row's `errorMessage`, fix the underlying cause, and let the pipeline requeue it — relabelling a failed task requeues it in the same call via `POST /tasks/<id>/label`. The PR is considered truly done only when the `Merge PR` row reads `done`.

Sources: [AGENTS.md](AGENTS.md#L71-L80)

## Waiting Is a Status: `locked`
The second guardrail reframes waiting. Some work cannot start until other work lands, and the pool models that wait as a **status** — `locked` — rather than as a retry loop an agent must babysit. A task whose declared dependencies have not yet departed their last stops sits in `locked`. It is *born locked* when the hold already exists at the moment the task is minted, and the pool's **30-second dependency sweep** locks it otherwise, storing the hold reason (`dependency lock: …`) on the row. The critical property is that the lock is **structural**: the claim CAS wins `queued` rows only, so no agent decision, no force-start marker, and no settings row can place a locked row onto a lane.

Sources: [AGENTS.md](AGENTS.md#L84-L94)

```mermaid
stateDiagram-v2
    [*] --> locked: born locked<br/>(hold exists at mint)
    [*] --> queued: no hold at mint
    queued --> locked: 30s sweep detects<br/>unmet dependency
    locked --> queued: sweep release<br/>(one cycle after dep departs)
    locked --> queued: POST /tasks/&lt;id&gt;/dependencies<br/>(empty list clears set)
    queued --> running: claim CAS wins
    running --> done
```

Only two transitions can move a row out of `locked`, and both are deliberate:

| Release path | Trigger | Effect |
|--------------|---------|--------|
| Sweep release | One cycle after the dependency departs its last stop | `locked -> queued` |
| Operator override | `POST /tasks/<id>/dependencies` with an **empty list** | Clears the set and releases at once |

Because the lock is structural, the correct behavior toward a locked row is to leave it alone. Never try to "just start" a locked task, and never cancel one because it looks stuck — waiting is the pool's decision, and the row is doing exactly what it was told.

Sources: [AGENTS.md](AGENTS.md#L95-L103)

## Declare the Dependency at Issue Time
The lock only works if the dependency is declared, and the declaration happens at issue time so there is **no window** in which an agent can claim work whose prerequisite has not landed. A single line in the issue body is enough:

```
Depends on: owner/repo#123
```

The same declaration can be supplied through `./ingest.sh --depends-on "owner/repo#123, owner/other#9"` or via the `dependencies` field on `POST /tasks`. Any of these makes the minted task **born locked**. The reciprocal obligation is that when you file an issue which unblocks another, you say so in the blocker's body and in the dependent's `Depends on:` line — the declaration is a two-sided contract, not a one-sided note.

Sources: [AGENTS.md](AGENTS.md#L105-L115)

## Fix It Once, at the Package Level
Dependency locking is the orchestration mechanism behind a deeper architectural rule: **we own this ecosystem, so a defect in a shared package is fixed in the package, once** — never patched around in each consumer. When `zuraffa_*` needs a capability, the capability lands in the framework package; when a bug reproduces in a base package, the fix belongs there and the dependents simply consume the release. A fix that lands in only one app is, by definition, an incomplete fix that must be ported down to the package that owns the behaviour.

The dependency rule is precisely what makes "solve it once, at the layer that owns it" enforceable across repositories. When a change spans repos, you declare the dependency with `Depends on:` so the consumer's task stays `locked` until the package's PR merges. The lock is not a limitation — it is the guarantee that the shared fix is genuinely in place before any consumer builds on top of it.

Sources: [AGENTS.md](AGENTS.md#L117-L132)

## Where These Guardrails Sit in the Collaboration Model
These two rules are two of several marked blocks in the agent contract, and each owns a distinct concern so the boundaries stay clean. The pool and dependency rules govern *review and ordering*; the lockfile-alignment and upgrade-chore rules govern *release hygiene*; and the ephemeral-clone and concurrency rules govern *where and how hard* work executes.

| Concern | Governing block | Documented on |
|---------|-----------------|---------------|
| PR review → fixes → merge chain | `pool-pr` | This page |
| Waiting as a `locked` status | `dependency-rule` | This page |
| Fix once at the package level | `dependency-rule` | This page |
| Lockfile alignment & upgrade chores | `dependency-bump-rule` | [Dependency Hygiene: Lockfile Alignment and Upgrade Chores](19-dependency-hygiene-lockfile-alignment-and-upgrade-chores) |
| Ephemeral `/tmp` clones & concurrency caps | `tmp-clone`, `test-concurrency` | [Work Isolation in Ephemeral Clones and Test Concurrency Caps](22-work-isolation-in-ephemeral-clones-and-test-concurrency-caps) |
| Misfire stop-and-report protocol | `misfire-rule` | [Agent Rules of Engagement and the Misfire Protocol](20-agent-rules-of-engagement-and-the-misfire-protocol) |

Sources: [AGENTS.md](AGENTS.md#L19-L37), [AGENTS.md](AGENTS.md#L135-L173), [AGENTS.md](AGENTS.md#L175-L215)

## Next Steps
With the review-to-merge chain and the dependency lock understood, continue to [Work Isolation in Ephemeral Clones and Test Concurrency Caps](22-work-isolation-in-ephemeral-clones-and-test-concurrency-caps) to see where the pool's lanes actually run and how test fan-out is capped. To understand how the PR you hand to the pool is opened in the first place, revisit [Adapter Anatomy: Channel, Port, Exception, and Registration Seams](11-adapter-anatomy-channel-port-exception-and-registration-seams) and the bug/chore PR commands. For the release-side counterpart to dependency locking, read [Dependency Hygiene: Lockfile Alignment and Upgrade Chores](19-dependency-hygiene-lockfile-alignment-and-upgrade-chores).