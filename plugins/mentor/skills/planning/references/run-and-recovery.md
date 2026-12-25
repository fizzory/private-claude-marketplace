# After Proceed state diagram, Done review template, and retraction

Read this reference when running **After Proceed**, writing the **Done review**, or
**Retracting an approval** in `planning`.

## Run state machine {#run-state-machine}

```mermaid
stateDiagram-v2
  [*] --> building: Proceed, run marker written
  building --> grading: step built
  grading --> ticked: saved verdict, PASS row, record-write, tick
  grading --> building: FAIL, retry once
  grading --> replanning: FAIL twice
  replanning --> building: re-plan 1 per step, 3 per run
  replanning --> failed: limit hit
  building --> paused: always-pause item, or stop word
  paused --> building: human answers, resumed row
  ticked --> building: steps left
  ticked --> goal: all ticked
  goal --> deliver: verifier PASS on Goal check
  goal --> replanning: FAIL
  deliver --> done: deliverable handed over
  done --> [*]
  failed --> [*]
```

### Wait for delegates {#wait-for-delegates}

The state helper closes the claim and its companions on a final transition. While the
owned run is `in_progress`, a Stop hook may name the next action once per unchanged stall.
Before yielding for a background delegate, use the host's in-flight task signal or declare
the wait through the host adapter (`adapters/claude/README.md#shared-run-contract` or
`adapters/antigravity/README.md`). When a job cannot wake the session, hold the turn with
one bounded foreground wait (from the host's monitor/task-wait or delegate tool) and
repeat until the result lands — applying the bounded-wait rules in `merging` → **Step 2 —
One bounded watch**. If a partial completion leaves another job pending, declare that wait
before yielding again.

## The Done review template {#done-review-template}

Every terminal transition — `done`, `paused`, and `failed` — writes `## Done review` into
`plan.md` (and into whatever a playbook's deliver mode hands over); chat reports it with
the one-line verdict only. Keep three parts, organised by the plan's use case scenarios:

1. **Per scenario: expected vs observed, with evidence.** Text evidence (command output,
   logs, responses) goes inline as short excerpts. Screenshots and larger captures are
   saved under `.mentor/plans/<slug>/evidence/` and cited as
   `local: .mentor/plans/<slug>/evidence/<file>` (the folder is gitignored, so say so).
   Anything not capturable reads `evidence: not capturable on this host, verify by
   <command>`.
2. **Runbook, only when the deliverable needs steps after hand-over** (a migration, a flag
   flip, a deploy, a config or secret change): numbered steps under **Before**,
   **Hand-over**, **After**, and **Rollback** (a playbook may rename them). Otherwise one
   line: `Runbook: n/a, hand-over is self-contained`.
3. **Leftovers** in plain words — follow-ups, gaps, known-broken items. Fix a mid-run
   discovery only when the Goal check, the current step's `Done when:` or the delivery grade
   (a `[GOAL]` gap) cannot pass without it; list everything else here so related work does
   not expand the run. Do not
   park or capture leftovers yourself; what happens to them is the user's call.

Under it, render the decision log **grouped by use case**, `review?: needed` rows first
within each group. The flat table stays canonical; this rendering is for the reader.

## Retracting an approval {#retract-procedure}

When an approval lands that the user did not intend ("no, that wasn't approved yet"),
re-arming the gate is only half the fix — every approval path (`approve-plan.sh` and
`--deliver`) also promoted `.state.json` to `approved`, while `begin-plan.sh` touches only
the marker:

```bash
bash "${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}/hooks/begin-plan.sh"                                       # re-arm the gate
bash "${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}/hooks/plan-state.sh" set <slug> draft --note "approval retracted"
```

1. **Confirm the re-arm actually took before telling the user it did.** `begin-plan.sh`
   can refuse outright (a live legacy repo-global `.planning` marker fail-closes against
   every worktree):

   ```bash
   bash "${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}/hooks/plan-state.sh" gate   # expect ARMED
   ```

   Anything other than `ARMED` means `begin-plan.sh` printed a refusal — resolve that
   first (wait for the legacy marker's owning session, or get the user's explicit
   authorization to remove it by hand). The plan is not re-protected until `gate` reads
   exactly `ARMED`.

2. **Re-own when retracting from a different worktree.** The gate re-arms per-worktree,
   but `.state.json`'s `owner` still points at the drafting worktree. Re-own before the
   next approval (skip only when certain this is the same worktree; `init` is idempotent
   and never lowers state):

   ```bash
   bash "${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}/hooks/plan-state.sh" init <slug>   # re-owns to THIS worktree, last-init-wins
   ```

3. **Tell the user two things as you do it:**
   - **The plan must be re-written before it can be approved again** (the re-armed
     marker's fresh mtime makes `approve-plan.sh` refuse the older `plan.md`; any real
     revision clears it).
   - **Retraction is a pre-implementation act** — if any step is already ticked, work has
     shipped, so surface that as a rollback decision rather than writing a `draft` state
     the tick derivation will outrank anyway.
   (Full mechanics: [rationale.md](rationale.md) → **Retracting an approval — why each of
   the three steps is required**.)
