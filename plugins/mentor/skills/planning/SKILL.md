---
name: planning
description: >
  Plan and run goals with one approval, a durable .mentor/ plan and independent
  checks. Use to create a plan (including design or scope before work),
  run a goal end to end, prototype UI or layout variants to try and pick from,
  or continue executing an identified approved .mentor/ plan.
  NOT for looking back at a finished session to turn its lessons into skills (the
  retrospective skill), batch harvesting across sessions (loom), progress/status recall or handoff
  notes, routine plan-document edits, direct edits/refactors without a plan or
  end-to-end request, ordinary how/why questions, standalone shipping/merging,
  or bare mockups (previewing).
---

# mentor Plan

## Host portability

Use a structured question UI when the host offers one; otherwise ask the same focused question directly and wait for the answer. If delegated agents are unavailable or prohibited, perform the required research, review, or implementation serially and retain the same evidence, scope, and verification contract. Treat Mentor helpers as optional host integrations: resolve them with `PLUGIN_ROOT` first, then `CLAUDE_PLUGIN_ROOT`; if neither is available, work from the repository's durable `.mentor/` artifacts and report any state action that cannot be performed safely. This rule overrides later host-specific tool names, preserving user choice and plan continuity across hosts.

When the host reports that the user answered with a message instead of picking an option
("the user sent a message instead"), that message is the answer: read it and map it onto
the open question — never say the reply was lost or ask them to repeat it (Step 6 still
governs approvals; see `references/rationale.md` → **Host portability — why a "sent a
message instead" reply is the answer**).

The flow: check the gate & load the constitution → clarify if needed → create the draft,
pick a playbook & research → triage open questions (evidence, decision-maker, human) →
complete the Markdown plan → (optional review page via `mentor:previewing`, on request) →
**the one human approval** → run until the Goal check passes → deliver with a Done review
(`AGENTS.md` → Mentor core concept).

While this worktree's `.planning.<wt-id>` marker (or legacy repo-global `.planning`) is
armed, `plan-gate.sh` blocks repo edits outside `.mentor/` (the plan, opt-in review page,
and `diagram_renderer` in `.mentor/config.json`). Do not run repo-mutating shell commands
during planning either.

**Retrospectives are not planned here.** A retro request, or a saved plan whose
`## Playbook` names `retrospective` or `playbook-retrospective`, belongs to the
[retrospective skill](../retrospective/SKILL.md): hand it over without arming or
approving a gate, and never clear an existing live edit gate.

## Step 0 — Gate & constitution {#gate}

Direct planning entry point (natural language, host skill picker, or Claude Code's
`/mentor:plan`). **Do not edit repo source files while planning; write only durable
`.mentor/` artifacts until explicit approval.** Resolve optional Mentor helpers portably:

```bash
plugin_root="${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}"
if [ -n "$plugin_root" ] && [ -f "$plugin_root/hooks/plan-state.sh" ]; then
  mentor_dir="$(bash "$plugin_root/hooks/plan-state.sh" dir)"
  gate="$(bash "$plugin_root/hooks/plan-state.sh" gate)"
  printf 'MENTOR_HELPERS=available\nGATE=%s\n' "$gate"
else
  repo_root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
  mentor_dir="$repo_root/.mentor"
  gate="ADVISORY"
  printf 'MENTOR_HELPERS=unavailable\nGATE=ADVISORY\n'
fi
```

When `GATE=ARMED`, observe the edit gate (`references/rationale.md` → **Step 0 — the
armed-gate check**). `STALE`, `RELEASED`, and `ARMED_ELSEWHERE` do not gate this worktree.
When `GATE=ADVISORY` or non-armed, continue directly without sending the user to a slash
command, state that no host-level edit gate is active, and do not run `begin-plan.sh`
merely to simulate a command facade.

**An already-approved plan goes straight to implementation.** When the facade printed
`ALREADY APPROVED: <slug>`, or on direct entry the user named an existing plan whose
sidecar (`jq -r '"stored=\(.state // "") owner=\(.owner // "") note=\(.note // "")"' "$mentor_dir/plans/<slug>/.state.json"`)
has `stored` = `in_progress` (regardless of ticks) or `approved` (not past approved per
`plan-state.sh query --slug <slug> --format tsv --fields state`) and `owner` matches this
worktree or is empty (if another worktree owns it on direct entry, ask first): load the
constitution below, read `references/playbooks.md` and `Read` each `## Playbook` file
(accepting inline/next-line values and released aliases without rewriting the plan); check
sidecar `note` (**not individually reviewed** → confirm before building; `paused:` →
resolve that row's question first); run `plan-state.sh begin-run <slug>` before editing or
dispatching (if refused, surface owning session and stop — see
[Claude adapter](../../adapters/claude/README.md#shared-run-contract) /
[Antigravity adapter](../../adapters/antigravity/README.md); use artifact fallback without
helpers; `plan-state.sh set <slug> draft` re-plans, `/mentor:plan <slug>` in Claude Code);
load `references/principles.md` once per context (re-check inherited claims backed by
neither a tick nor a verdict — **a passing prior self-report is not the proof** — without
blanket re-grading supported history); then skip Steps 1–6 and jump to **After Proceed**
(`{#implement}`).

**Load the constitution.** Resolve `constitution_path` from `$mentor_dir/config.json`
(re-deriving `$mentor_dir` per the Step 0 block if in a separate shell):

```bash
repo_root="${mentor_dir%/.mentor}"
const_rel="$(jq -r '.constitution_path // empty' "$mentor_dir/config.json" 2>/dev/null)"
const_path="${repo_root}/${const_rel:-.mentor/constitution.md}"
```

If `$const_path` exists, `Read` it now and prove compliance in **Constitution Check**
(Step 4). If absent but `docs/constitution.md` or `CONSTITUTION.md` exists at repo root,
suggest `/mentor:constitution` once to adopt it by reference; else skip Constitution Check.

## Step 1 — Clarify (optional) {#clarify}

If the request is ambiguous — unclear scope, multiple plausible interpretations, missing
acceptance criteria — invoke `Skill(skill="mentor:grilling")` before designing anything.
Skip this for well-specified tasks.

## Step 2 — Research {#research}

**Create the plan file before research.** Scan existing plans via
`plan-state.sh list --owners` (or `find "$repo_root/.mentor/plans" -mindepth 2 -maxdepth 2
-name plan.md` without helpers). Reuse only an obvious same-topic slug owned by this
worktree or unowned (`-`), reading its `plan.md` and sidecar `note` via the
helper-resolved plans dir rather than a CWD-relative path (linked worktrees miss main's
`.mentor/`): `jq -r .note "$(bash "${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}/hooks/plan-state.sh" dir --plans)/<slug>/.state.json"`
(without helpers, `$repo_root/.mentor/plans/<slug>/` + `owner`); mint fresh (kebab-case,
≤30 chars) when uncertain or owned elsewhere. Create or reuse in one call:

```bash
plugin_root="${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}"
if [ -n "$plugin_root" ] && [ -f "$plugin_root/hooks/plan-state.sh" ]; then
  plan_md="$(bash "$plugin_root/hooks/plan-state.sh" start "<slug>")" || exit 1
else
  repo_root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
  plan_md="$repo_root/.mentor/plans/<slug>/plan.md"
  mkdir -p "$(dirname "$plan_md")"
fi
plan_dir="$(dirname "$plan_md")"
echo "$plan_md"
```

Without helpers, preserve any existing `.state.json` (never invent or overwrite one).

**Track every plan write on every host.** Run `plan-state.sh drift <slug>` before editing
a changed plan, and run `plan-state.sh record-write <slug>` immediately after every mentor
write to `plan.md` (never merely to clear a change notice). Start a new skeleton with the
title, `Rev 1 · YYYY-MM-DD · Research started`, plan-level `Goal:`, `## Context`,
`## Research notes`, and flat `## Decision log` (extend reused drafts without overwriting
content/Rev history). Append findings and decision rows as they land (keeps research and
decisions recoverable through compaction); leave abandoned skeletons as `draft`.

**Pick a playbook.** Read `references/playbooks.md`, match the requested plan
deliverables to its "Loads when…" entries, then `Read` each matching file as a reference.
Do not select from the session's skill list or invoke playbook skills; deliverables,
rather than incidental code or installed skills, determine the match. An ordinary
question outside a plan loads no playbook. A selected file supplies these overlays at the
named points:

| Overlay | Read at |
|---|---|
| Research directives | this step |
| Definition of done | Step 4 `## Goal check` and each `Done when:` |
| Extra always-pause items | the run (After Proceed), on top of the constitution's |
| Deliver mode | the run's deliver state |
| Evidence kinds | the Done review |
| Run rules (optional; absent means none) | After Proceed, throughout the run |

Record the indexed names as `## Playbook` and a decision-log row. No match → general flow
alone (`## Playbook` reads `none`, delivery owner `general`). A user explicitly naming or
refusing a playbook in plain words wins over the match.

**Combine overlays before approval.** Definitions of done combine with AND, scoped per
artifact. Choose one delivery owner during planning (a selected playbook or the general
flow), record it in the decision log, and include compatible secondary outputs in its
delivery. Deduplicate research and evidence; union always-pause items with the
constitution's or built-in list. Resolve incompatibilities before approval, never by load
order; do not add a prototype overlay mid-plan.

Load `references/principles.md` once per context before research (re-read after
compaction); at later decision points revisit only the relevant entry. Gather the facts
each decision turns on with `file:line` evidence and a short list of open questions (if
touching a second repo, resolve its real path — the edit gate protects only CWD's repo).

**Never search `.mentor/` with a recursive `grep` — use `sweep`.** Ignore rules make
recursive grep return a false zero (`references/rationale.md` → **Step 2 — why searching
`.mentor/` needs `sweep`, not a grep**):

```bash
[ -d "${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}/hooks" ] || { echo "ERROR: Mentor helper unavailable — set PLUGIN_ROOT (or use the Claude compatibility fallback) or use the documented artifact fallback" >&2; exit 1; }
bash "${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}/hooks/plan-state.sh" sweep "<pattern>" --roots plans
```

Zero is trustworthy only when `files=` is non-zero; exit **2** + `NOTHING-SEARCHED` means
nothing was read.

During active research (not during playbook selection), read
[references/research-and-triage.md](references/research-and-triage.md#step-2-research-directives)
(siblings in category, bad-state producers, mirrored registries, reusing prior
same-session research/grilling, verifying CLI/live-system/environment claims, and loading
session vendor/SDK skills before memory).

## Step 3 — Triage open questions & decisions {#decisions}

Drain every open question before drafting so the plan encodes decisions, not question
marks. Revisit only the relevant `references/principles.md` entry; name a principle in the
decision log only when it changes a choice. Triage each item into one bucket, in order:

1. **Codebase-answerable** — settled by files, config, history, docs, or existing decision
   log (grep it first). Answer it yourself; never ask the human what the material can
   answer.
2. **Experiment-settleable** — run a quick probe in `mktemp -d` (or
   `.mentor/plans/<slug>/evidence/` when worth keeping) and log the probe + output.
3. **Constitution-covered** — reversible call within the constitution's Decision authority
   (or ordinary good practice). Dispatch a decision-maker (below) and log its choice.
4. **Product call** — preference, direction, uncovered trade-off, or always-pause item.
   Queue for the human (before approval only; mid-run see After Proceed steps 4–5).

Drop **immaterial** items or log as a flagged assumption. **Skip condition:** if zero
product calls survive triage, proceed directly to Step 4; never manufacture questions to
fill the step.

### Role resolution {#decision-maker}

Delegate only work the goal needs, resolving every needed role by its described domain or
purpose. Open every role brief with the plan-level `Goal:` line verbatim (or `Goal:`
followed by the user's request if no plan exists; for a released plan without one, derive
one sentence from Context + Goal check, cite them, and leave the saved plan unchanged),
followed by the local task.

- **Purpose:** decide system design (architecture, backend, data, infra, or rollout);
  decide what a person sees or does; decide scope, process, or docs; research facts;
  build the artifact; grade the result independently; or settle conflicting findings.
- **Resolution order:** explicit session mapping first; else an installed agent whose
  description fits the needed domain/purpose; else a general-purpose agent briefed for
  that purpose (including `"decide; do not ask"` for decision work); else perform serially
  in the main thread with the same scope, evidence, and verification contract (labelled
  `self-graded` when grading).
- **Effort, model, and provider** come from an explicit session mapping or the host's role
  config — never picked inside a brief.

Before dispatching decision-makers or asking the human, follow
[references/research-and-triage.md](references/research-and-triage.md#step-3-decision-maker-and-question-rules)
(decision-maker batch/round contract, mid-loop scope-change pauses, question batching,
free-typed bulk-accept span confirmation, standalone decision briefs with quoted
`file:line` / `(Recommended)` / `preview` ≤10 lines, and deferrals/re-asking).

## Step 4 — Complete the Markdown plan {#write-the-plan}

Complete Step 2's existing `plan_md` inside `.mentor/` (never a timestamped copy or a
host-native plans dir). Revise with whole-section `Edit`s (re-`grep -n` anchors right
before editing; full `Write` only for a restructure). Before drafting, read
[references/plan-content-spec.md](references/plan-content-spec.md) for all 12 required
sections in order, plus visualization, state-vocabulary, workspace-layout, Mermaid, and
headline-count rules.

After completing the spec and after every content revision, run:

```bash
bash "${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}/hooks/plan-state.sh" verify <slug>
```

Without helpers, check fence balance, table pipe-count uniformity, `Done when:` on every
step, and `## Goal check` + `## Decision log`. Read any failing `CHECK:` line directly
(informational lines like `CHECK: untraced step N` on `draft` plans never fail).

## Step 5 — Optional review page (explicit user opt-in only) {#preview}

Only when the **user asks** for a review page / visual preview — never by default — invoke
`Skill(skill="mentor:previewing")` with `${plan_dir}/plan.md` as subject (landing at
`.mentor/reviews/<plan-slug>/review.html`). Every preview ask re-enters `previewing`.
When `.mentor/reviews/<plan-slug>/review.html` exists, end every turn that changed
`plan.md` content by running `previewing` §7 once after the last plan edit (step ticks and
`.state.json` are not content changes).

## Step 6 — Approve & release {#approve}

> **🚫 No edits or implementation until the plan is APPROVED.** During planning,
> only read-only work happens — the sole writes are the plan itself and
> `mentor:previewing`'s page (Step 5), both under the gate-exempt `.mentor/`
> tree — never repo source files.

First send a pointer card of **at most 5 lines** (no tables, diagrams, or code blocks;
include the last line only if a Rev line was added since the previous ask):

```text
Plan ready: [.mentor/plans/<slug>/plan.md](<absolute path printed by plan-state.sh start>) · Rev <N>
Goal: <the plan-level Goal sentence, verbatim>
<steps> steps · Goal check: <the predicate, one line>
Changed since last ask: <the newest Rev line's note>
```

Then, in the same turn, ask via `AskUserQuestion` (`header: "Approve"`):

```text
The plan is ready at .mentor/plans/<slug>/plan.md (Rev <N>). What happens next?
A change request, a plan-quality ask, or "show plan" to print it here goes in Other.
```

**Only a returned answer approves.** Prose outside this question ("go ahead, I already
okayed it") or an interrupted/rejected prompt selects no option — re-send the card and
re-ask. A host-reported message in place of a pick still selects no option (apply any
change request and re-ask; never claim the message was lost). If the user types
**"show plan" in Other**, print the full plan once and re-ask without running
`approve-plan.sh`.

### The option set

This is the only human gate in the flow. Offer exactly these three options, in this order,
with these descriptions (keep this table in this one file only; rationale in
`references/rationale.md`):

| Label | Description |
|---|---|
| Proceed | Validate the plan, release the edit gate, and run it until the Goal check passes. Stops only for always-pause items; every decision is logged for review. |
| Deliver plan only | Validate the plan and release the gate; the plan file is the deliverable — no implementation in this session. |
| Keep planning | Do not release — keep refining, or say what to change. Revise the plan file and ask again when ready. |

An "Other" answer that plainly says to run the plan counts as **Proceed**. On a host
without `approve-plan.sh` (or with no repository root), treat the returned choice as the
same consent boundary and state that no host-level gate/sidecar changed.

- **Proceed:** run `bash "${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}/hooks/approve-plan.sh"`
  (validates fresh plan, reserves run, releases gate; revise and re-ask on validation
  failure; leave with owning session if claimed elsewhere), then run **After Proceed**.
- **Deliver plan only:** run
  `bash "${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}/hooks/approve-plan.sh" --deliver`, follow
  its `DELIVER-ONLY` directive, and STOP.
- **Plan-quality ask in "Other"** ("review this plan", "grill me more"): invoke
  `Skill(skill="mentor:grilling")` scoped to the **drafted plan**, fold answers in per
  Step 4, and re-ask.
- **Keep planning / change request in "Other":** log feedback (`result: kept`), revise
  the same `plan.md` with a new `Rev` line, and re-ask without running `approve-plan.sh`.

### After Proceed — run until the Goal check passes {#implement}

Drive the plan to its Goal check without asking and log every choice (`AGENTS.md` → Mentor
core concept, rules 1–6). Read selected playbooks' optional **Run rules** first and follow
them throughout. Full state diagram and **Wait for delegates** mechanics live in
[references/run-and-recovery.md](references/run-and-recovery.md#run-state-machine).

| Transition | State call (`plan-state.sh …`) | Run marker |
|---|---|---|
| Proceed | `approve-plan.sh`, then `set <slug> in_progress` | written |
| paused | `set <slug> approved --note "paused: row N"` | kept |
| resumed | `set <slug> in_progress` | kept |
| failed | `set <slug> failed --note "<what broke>"` | removed |
| done | `set <slug> implemented` (after Goal-check PASS, Done review, delivery) | removed |

**The loop:** (check `drift <slug>` before edits; run `record-write <slug>` after every
mentor write to `plan.md`; keep step bodies on `-` bullets, never numbered sub-items; do
not mirror ticks into a separate todo list — `failed` and `paused` cannot be derived from
ticks):
1. `set <slug> in_progress`; build steps in order.
2. **Grade every step independently:** run any pre-grade playbook Run rule first, then
   dispatch one fresh verifier (`Goal:` first, then step's `Goal:` and `Done when:`) per
   `references/verifier-contract.md` and Role resolution. Wait per
   [Wait for delegates](references/run-and-recovery.md#wait-for-delegates), save verbatim
   to `verdicts/step-N.md`. On PASS, append `Step N graded` row (`verdicts/step-N.md ·
   <grading> · <author>/<verifier> family`, result `PASS`), then run `record-write <slug>`
   and `tick <slug> <N>` (per step, never batched).
3. **FAIL:** revisit relevant `references/principles.md`, fix `[GOAL]` gaps, re-grade once
   with a fresh verifier. Second FAIL → write down and test any shared premise, then
   **re-plan** (`review?: needed`; cap: 1/step, 3/run; **never weaken `Done when:` or Goal
   check**). Limit hit → `failed`.
4. **Uncovered choices:** triage per Step 3 and log a row. **It never becomes a question
   to the human**; a reversible product call goes to a decision-maker, logged
   `review?: needed`. Fix a mid-run discovery only if the Goal check, the current
   `Done when:` or a `[GOAL]` gap in the delivery grade needs it; otherwise list as a leftover.
5. **Pause only for always-pause items** (constitution, built-in default at
   `constitution-authoring` → "The autonomy contract", or playbook extras) or a stop word
   (`"stop"`, `"pause"`, `"wait"`): log `paused`, set paused state, write Done review,
   emit verdict line + one question; on answer log `resumed` and resume.
6. **Verify & Goal check:** after all steps are ticked, dispatch fresh verifiers per
   `## Verification` topic (`verdicts/topic-N.md`), write `## Done review`, then dispatch
   the **Goal check** verifier (`verdicts/goal.md`). FAIL re-enters step 3 for the owning
   step.
7. **Deliver:** follow Step 2's single delivery owner (including recorded compatible
   secondary outputs). When the general flow owns delivery, hand the deliverable named in
   the Goal check to the human and point to the Done review in `plan.md`; otherwise follow
   that playbook's Deliver mode. (For a released plan with no recorded owner, use its
   selected playbook's Deliver mode, or the general flow for `none`.)
8. **Close:** run `set <slug> implemented`, emit the verdict line, and offer a one-line
   retrospective (`/mentor:retro` or "ask for a retro of this session") unless
   `## Playbook` names `retrospective` / `playbook-retrospective`.

**Terminal verdict line (`PASS`, `paused`, or `failed`):**

```text
<PASS|paused|failed> · <ticked>/<total> steps · <k> decisions need review · <m> leftovers · <plan path>
```

List each leftover on one short line underneath when `<m> > 0` (plus Deliver-mode review
URLs / post-delivery grade line). Derive counts from the last `tick` (or `plan-state.sh
query --slug <slug> --format tsv --fields steps.ticked,steps.total`), flat `review?:
needed` rows, and Done review leftovers; keep the full Done review in `plan.md`.
**A plateau is not a stop** only while untried hypotheses remain within caps (two
identical failures with no new evidence → re-plan; genuine dead end → `failed`). **Hosts
without a Stop hook or subagents** run the loop continuously in-thread and verify serially
labelled `self-graded`.

#### The Done review {#done-review}

On every terminal transition (`done`, `paused`, `failed`), write `## Done review` into
`plan.md` per [references/run-and-recovery.md](references/run-and-recovery.md#done-review-template):
(1) per-scenario expected vs observed + evidence, (2) Runbook (or `Runbook: n/a,
hand-over is self-contained`), (3) Leftovers in plain words (never park/capture them
yourself), plus the decision log rendered **grouped by use case** (`review?: needed` first).

### Retracting an approval {#retract}

To retract an unintended pre-implementation approval, follow
[references/run-and-recovery.md](references/run-and-recovery.md#retract-procedure): re-arm
(`begin-plan.sh`), confirm `plan-state.sh gate` is `ARMED`, run `set <slug> draft --note
"approval retracted"`, re-own via `init <slug>` if in another worktree, and tell the user
`plan.md` must be revised before re-approval (ticked steps require a rollback decision).
