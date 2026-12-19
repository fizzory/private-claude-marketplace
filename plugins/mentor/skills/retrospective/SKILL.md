---
name: retrospective
description: >
  Run a retrospective of one finished agent session, the current one or one named by
  id or transcript path, and turn its lessons into skill changes delivered as one PR/MR
  per repository for human review, without plan approval. Use whenever the user says
  "retro", "retrospective", "do a retro of this session", "reflect on this session",
  "lessons learned", "what went wrong today", "what should become a skill", "turn this
  session into a skill", "turn what I keep doing into a skill", "lessons from today's
  session", "look back over what we did", or "is any of this worth a skill", including
  right after a mentor plan finishes. Rebuilds the
  session from disk even when short, compacted or delegated to subagents and workers, and
  ends with a short report of lessons, changes and what needs the user. NOT for batch
  harvesting across many sessions or a whole project (loom), planning or running forward
  work (planning), progress or status recall, handoff notes, or standalone shipping or
  merging.
---

# mentor Retrospective

A retrospective looks back at **one** finished session and asks what should change in
how the agent works next time. It rebuilds the session from disk, finds the lessons,
applies the ones worth keeping as skill changes, and opens one PR/MR per repository. The
user's single review is that PR/MR, and only a human merges it.

This skill is separate from `planning` on purpose. A retro is not a plan: nobody approves
it first, and the user wants lessons back, not a progress report. It still honours the
retrospective exception in the marketplace's `AGENTS.md` → Mentor core concept: done is
a check, every choice is logged, and a grader that did not build the work grades it.

Editing-only rationale, including what was ported from pstack and why this is a
standalone skill with one grader, is in [references/rationale.md](references/rationale.md).
Read it when editing or questioning a rule.

## Host portability

Use a structured question UI when the host offers one; otherwise ask the same focused question directly and wait for the answer. If delegated agents are unavailable or prohibited, perform the required research, review, or implementation serially and retain the same evidence, scope, and verification contract. Treat Mentor helpers as optional host integrations: resolve them with `PLUGIN_ROOT` first, then `CLAUDE_PLUGIN_ROOT`; if neither is available, work from the repository's durable `.mentor/` artifacts and report any state action that cannot be performed safely. This rule overrides later host-specific tool names, preserving user choice and plan continuity across hosts.

```bash
plugin_root="${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT:-}}"
[ -n "$plugin_root" ] && [ -f "$plugin_root/hooks/plan-state.sh" ] \
  && echo "MENTOR_HELPERS=available" || echo "MENTOR_HELPERS=unavailable"
```

## What the user sees

The user asked for a retro to learn from the session. Every line about the machinery
(reviewers, graders, steps, decision logs, file paths) takes attention away from that,
so the chat carries exactly two messages:

1. **One start line** when work begins, naming the session in plain words, e.g.
   "Looking back at this session (the billing export fix). I'll come back with what it
   taught and a PR."
2. **The report** at the end. In between, send no text at all: not between tool calls,
   not when a phase finishes, not while you wait. Lines like "Now building the evidence
   graph" or "Validator passes, dispatching the grader" are the plan-run narration this
   skill exists to remove; the record already holds the progress. Speak mid-run only when
   something blocks and only the user can unblock it.

When the retro drafted a mentor issue, one question follows the report in the same turn
(**5. Offer the mentor issue**); it is part of the report, not a third update.

Report template (a fictional example; keep the shape and replace the content):

```markdown
**Retro: fixing the billing export (2026-12-03)**

What the session taught
- Tests were re-run in full four times to check one failing case; running it alone first finds the cause faster.
- The export column order was guessed twice; the schema file is the source of truth.

What changed — PR: https://github.com/acme/tools/pull/41
- billing-export: reads column order from the schema file instead of guessing
- test-triage (new): re-runs one failing test alone before changing code

Needs you
1. Confirm in the PR: should test-triage be its own skill, or part of shipping?
2. Merge the PR when you are happy with it.

Ideas for later (not started)
- A check that fails when the export and the schema disagree.
```

Rules for the report:

- **What the session taught:** at most 3 lines, each a plain lesson. Name what went
  well as well when the synthesis records it, so a working habit is kept, not just
  mistakes fixed.
- **What changed:** one line per change, grouped by skill, saying what the agent now
  does differently. Never describe the diff.
- **Needs you:** numbered, and only things the user must act on: review calls from the
  PR's "Needs your call", pushes or merges they own, files kept local.
- **Ideas for later:** at most 3, the rest stay in the PR's review notes.
- **Keep the machinery out of the framing.** Headings, status lines and progress
  narration never show a status line such as `PASS ·`, `<n>/<n> steps` or `decisions
  need review`, the `.mentor/` path, or the terms lens, synthesizer, verifier, Goal
  check, decision log or Accepted. A lesson or change line may still use a domain word
  ("steps", or "verifier" in a retro of a mentor session), because that is content.
- **No `.mentor/` path anywhere in the report**, lesson and change lines included: the
  record and the PR body draft are the reviewer's, not the user's. Name a kept-local file
  by its `~/…` path. A printed mentor issue body is the one exception: it may quote
  mentor's own text, which can name `.mentor/` paths.

Variants of the "What changed" block and the report:

| Case | What to write |
|---|---|
| One repository, PR opened | `What changed — PR: <url>` |
| Several repositories | one `What changed — PR: <url>` block per repository; PR and kept-local blocks may mix |
| Kept local (outside git, no remote, or a destination gate kept it) | `What changed — kept local`; each line names its `~/…` path and why; "Needs you" says what to do with the files |
| PR not opened (push failed, `glab` missing) | `What changed — not opened (<reason>)`; "Needs you" says what to do |
| Zero changes | "No skill changes this time." plus the lessons and any ideas for later |
| Failed check | "Needs you" item 1: "The final check failed: <what>. The PR is open for review but not ready." |
| Partial coverage | one line under the title, e.g. "Read 3 of 4 parts; one worker's log was unreadable." |
| Paused (stop word, or an always-pause item) | one line saying why it paused and what resumes it |
| Mentor issue proposed | the report ends with `Proposed to mentor — <owner/repo> (<visibility>)`, the title, then the body; the question follows |
| Mentor issue filed | after **File it**, one line: `Filed for mentor's maintainers: <issue url>` |
| Mentor issue not filed (body below) | headless, a failed check or grade, or no repo, `gh` or issues: `Proposed to mentor — not filed (<reason>)`, the title and the full body, for the user to file by hand. After **Keep it**, send nothing more: the block the report already printed is the user's copy |
| Zero changes, mentor issue only | "No skill changes this time." plus the lessons, then the proposed-to-mentor block |

## Entry

`/mentor:retro` (Claude Code) and a natural-language retro request both start here. Skip
plan approval and pre-run human questions: the PR review is the human gate.

- **Live edit gate.** Check the own/legacy planning gate in the entry worktree before
  any evidence work or worktree creation (`plan-state.sh gate`). `ARMED` means a
  planning flow is open in this worktree: refuse, and leave the gate untouched.
- **Another run.** Refuse while another plan run is active or paused in this session:
  "Another plan run is active or paused in this session; finish or resume it first."
  Never repurpose its run marker.
- **Saved retro of this session.** Resume it (see **Resuming a saved retro**) instead of
  starting a new one.
- **New retro.** Pick a slug (`retro-<topic>`), run `plan-state.sh start <slug>`, write
  the record below, then validate with `plan-state.sh verify <slug>`, claim the run with
  `plan-state.sh begin-run <slug>`, and `plan-state.sh set <slug> in_progress`. Never
  call `begin-plan.sh` or `approve-plan.sh`: they belong to planning's approval and can
  promote unrelated drafts. Log this decision row verbatim: "no plan approval — retro
  playbook; the PR review is the human gate".
- **Identity.** Without a session id or path, resolve it from the host
  (`$CLAUDE_CODE_SESSION_ID` / `$CODEX_THREAD_ID` / `$ANTIGRAVITY_CONVERSATION_ID`), then a unique cwd + opening-prompt
  match; otherwise label the result `partial`. Never guess the newest file.
- Load the destination repo's constitution as planning does (planning
  [Step 0](../planning/SKILL.md#gate) → "Load the constitution"); its Always-pause list
  still binds this run.

## The record

The retro's durable record is `.mentor/plans/<slug>/plan.md`, so state helpers, `list`,
`sweep` and resume work as for any plan. It is short, because its reader is a reviewer
checking what happened, not someone approving a plan:

```markdown
# Retro — <YYYY-MM-DD>: <task in plain words>

Goal: <one sentence: turn this session's lessons into skill changes, one PR per repo>

## Playbook: retrospective

## Session
<identity, cutoff, transcript roots; coverage: "all N parts read" or each skipped part and why>

## Lessons
<what the session taught, plain words, each linked to the change it caused (or "no change")>

## Changes
| # | Agent now… | Destination | State |
|---|---|---|---|

## Goal check
<the definition of done below, filled in for this retro>

## Decision log
| # | use case | decision | why | evidence | result | review? |
|---|---|---|---|---|---|---|

## Done review
<grade result, PR URLs, kept-local paths and reasons, ideas for later, proposals not applied>
```

The `Goal:` line is required: the reviewer and synthesizer briefs open with it. There are
no implementation steps, ticks or Verification topics. The `## Changes` table replaces
them, and the single grade below covers every row.

## 1. Rebuild the session and review it

From the start line until the report, work without writing to the user (see
**What the user sees**): tool calls need no narration.

The reviewers are read-only. The parent saves each returned output under `evidence/` the
moment it lands, and on restart skips any phase whose evidence file already exists:

1. Follow [references/evidence-graph.md](references/evidence-graph.md) to write
   `evidence/manifest.json` and one digest per transcript. Rebuild from disk, never
   from memory: after compaction the parent's context holds only the latest summary.
2. Dispatch the three reviewers, [lens-judgment](references/lens-judgment.md),
   [lens-tooling](references/lens-tooling.md) and
   [lens-divergent](references/lens-divergent.md), as native subagents in parallel
   (serially in-thread, labelled `self-graded`, when the host has none). Wait for them in
   the foreground. Save each verbatim to `evidence/lens-<name>.md`.
3. Run [references/synthesizer.md](references/synthesizer.md) and save its return
   verbatim to `evidence/synthesis.md` (every block under its **Output** heading,
   **Mentor proposals** included). Fill `## Session`, `## Lessons` and `## Changes` from it.

Decide reversible choices from evidence, or through a decision-maker (planning's
[Role resolution](../planning/SKILL.md#decision-maker)), and log each one, marked
`review?: needed` when the user should look. Never ask the user mid-run.

## 2. Apply the accepted changes

Record the destination baselines (Deliver step 1) **before** the first edit. Then apply
each Accepted row. Follow the destination's skill-storage convention
(**Where outputs land**), and run skill-creator's `quick_validate.py` on each new or
edited skill as you go. With no Accepted rows, apply nothing. When the synthesis has **Mentor proposals**, still
run Deliver step 8 and **4. Grade once** before the report; otherwise go straight to the
report. Never invent a change. A row whose Destination is `mentor issue` is not applied: Deliver
step 8 drafts it.

## 3. Deliver: one PR/MR per repository

Use this sequence so each review contains only the retro's changes. Do not invoke
shipping's full workflow, `/simplify`, generic test commands or the software-change merge
tail. This skill is never co-loaded with planning's software-change playbook.

1. **Baseline before edits.** For every destination, walk up to its nearest existing
   ancestor directory, then resolve its git root with
   `git -C <that directory> rev-parse --show-toplevel`. Outside git, use a null root and
   keep the destination local. Before the first edit, save in `evidence/delivery.json`:
   root, HEAD, current branch, base branch (the documented integration branch, else
   `origin/HEAD`), remote, and every dirty path, staged and untracked included, with
   per-file baseline status. Then record the retro's exact edited paths as they happen,
   resource files, relative symlinks and deletions included. The snapshot is immutable
   on resume.
2. **Group and isolate.** Group applied paths by root. A path dirty at baseline cannot
   be isolated: keep it local and list it under **Needs your call**. For the rest, create
   `retro/<slug>` from `origin/<base>`, never from arbitrary HEAD. If the checkout has
   unrelated dirty content, sits on a non-base branch, or its HEAD differs from
   `origin/<base>`, use a separate `git worktree` from `origin/<base>` and copy only the
   retro's files, preserving symlinks and deletions. Transplant only the retro delta when
   it applies cleanly; otherwise keep that file local and name the conflict. Never stash,
   reset or stage someone else's work.
3. **Unavailable delivery.** Paths outside git, repositories with no remote, a missing
   `gh`/`glab`, an unavailable base, or an unresolvable isolation or delivery failure
   stay local and are reported with the reason. GitLab requires `glab` before any push.
   Repositories with no safely deliverable change get no PR/MR.
4. **Destination gates, then an exact commit.** Read each destination's `CLAUDE.md` and
   `AGENTS.md` and run its documented commit gates on the isolated result, from the
   delivery worktree. In this marketplace repo, run `/prune-instructions` as a headless
   caller (SAFE fixes only, CONFIRM findings unapplied under **Needs your call**), add its
   edits to the owned paths, then run `scripts/verify-plugin-edits <plugin>` for each
   changed plugin (and `--root` when required). Never bypass a required gate. If one fails
   or cannot finish unattended, keep the affected changes local and say why. Stage exact
   owned paths only, inspect the staged diff, and commit only the retro's changes.
5. **Body check, then open.** Fill [references/pr-body.md](references/pr-body.md) from
   `evidence/synthesis.md` and the Done review. Run
   `bash "${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}/hooks/retro-pr-body-check.sh" <body-file>`
   until it passes (without the helper, perform and record the same checks). Fix only
   the body, never the check. Open through shipping's
   [open-pr.md](../shipping/references/open-pr.md) with explicit root, branch, base,
   title and body file. Confirm the open PR/MR and its URL via `gh`/`glab`. A push or
   compare URL alone is **not opened**.
6. **Sibling links.** After every repository's PR/MR is open, rewrite each body so "Not
   in this PR" links the others. Re-run the body check and upload with
   `gh pr edit --body-file` (or the `glab` equivalent) only when it passes.
7. **Persist as you go.** Save each root, baseline, owned paths, delivery worktree,
   branch, commit, PR URL, body file and outcome in `evidence/delivery.json` as soon as
   it is known.
8. **Mentor issue draft.** When the synthesis has **Mentor proposals**, write
   `evidence/mentor-issue.md` and its title from them per
   [references/mentor-issue.md](references/mentor-issue.md), and run its `--issue` check
   with a `--forbid` for each destination repo basename, remote owner and
   `git config user.name`; fix only the draft. Resolve mentor's marketplace repo as your
   host adapter's **Mentor issue repo** describes
   ([Claude Code](../../adapters/claude/README.md), [Codex](../../adapters/codex/README.md), [Antigravity](../../adapters/antigravity/README.md)),
   confirmation included. Save `mentor_issue` (title, repo, visibility, check result, or the reason it is
   unavailable) in `evidence/delivery.json`. Never file it here.

**Go-ahead.** Running a retro is the user's go-ahead to commit its isolated changes, push a
new `retro/<slug>` branch and open the PR/MR. Do not ask, offer a button, or wait for a
yes. PR review replaces plan approval, never a destination constitution's Always-pause
item: when one blocks delivery, keep that repository local under **Needs your call** and
continue with the others. Never merge, enable auto-merge, or invoke `mentor:merging`,
even under a constitution merge grant: a human owns the merge. Never force-push or push to
a protected or base branch. Stop words ("stop", "pause", "wait") pause the run. The
go-ahead never covers the mentor issue: it is filed only on the user's explicit yes after
the report.

Lessons that contradict a plugin core concept, change a constitution, or change another
tool's config (e.g. agt roles) are never applied and never paused on. They go to the
Done review's proposals and to "Not in this PR".

## 4. Grade once

**Definition of done** (the record's `## Goal check`):
- Every applied change:
  - passes `quick_validate.py`;
  - has a description that triggers on the prompt that motivated it;
  - when the destination convention uses a symlink (e.g. `.claude/skills/<name>` plus a
    relative `.codex/skills/<name>`), has that link relative and resolving
    (`readlink` / `readlink -f`).
- Every repository with delivery available has an open, confirmed PR/MR whose body
  passes `retro-pr-body-check.sh`.
- Every other change is reported as kept local, with its reason.
- Every promoted mentor row is applied in a PR to mentor's own repository, kept local
  there with its reason, or present in `evidence/mentor-issue.md`, and that draft passes
  `retro-pr-body-check.sh --issue --title … --forbid …`.

After delivery and the Done review, dispatch **one independent grader**, a fresh
subagent that did not build the work, in the foreground. It grades every check above
against the real files and PRs. This overrides
[the verifier contract](../planning/references/verifier-contract.md)'s one verifier per
step and topic, because a retro has neither. Use that contract's brief and return format,
handing over the `## Goal check` and `## Done review`. Save the verdict as
`verdicts/goal.md` and log a row with its result. On a host without subagents, grade
serially and label it `self-graded`.

- **PASS**: `plan-state.sh set <slug> implemented`, remove the run marker
  (`rm -f "$mentor_dir/.run-<session_id>"`), then report.
- **FAIL**: fix the gap, push a new commit to `retro/<slug>` (never a force-push), and
  re-grade once with a fresh grader.
- **Second FAIL**: `plan-state.sh set <slug> failed --note "<check>"`, remove the run
  marker, and report the failed check under "Needs you". Never weaken the check to pass.
  A failed grade offers no mentor issue question; the report prints the draft as not
  filed.

## 5. Offer the mentor issue

Only after the report, in the same turn, and only when the run is not headless, the draft
passed its check, the grade passed, the repo resolved and `gh` can create issues there. Otherwise the report
already printed the draft as not filed, with the reason.

1. **Look for duplicates.** `gh issue list -R <repo> --search "<title words>" --state open
   --limit 5`. Name any likely duplicate in the question.
2. **Ask once.** "File the issue above in mentor's public repo `<owner/repo>`?" (name its
   real visibility when it is not public), with two options: **File it** and **Keep it**.
   The report already shows the exact title and body. With no question UI, ask in prose
   and wait. A headless run never asks and never files.
3. **File it** (an explicit yes only): `gh issue create -R <repo> --title "<title>"
   --body-file <draft> --label enhancement`, then confirm it with `gh issue view <url>
   --json url,state`. Log a row, save the URL in `evidence/delivery.json`, and send the
   one-line "Mentor issue filed" variant.
4. **Keep it**, or no answer: file nothing. The printed title and body are the user's
   copy; there is no later "file it" path, because a finished retro is not resumed.

Why the issue sits outside the go-ahead, and why it is drafted rather than filed by
default: [references/rationale.md](references/rationale.md) → **Why mentor lessons go
upstream**.

## Resuming a saved retro

A retro record for the requested session (`## Playbook: retrospective`, or the released
`playbook-retrospective`, inline or on the next line) in state `approved` or `in_progress`
is resumed, not restarted:

- Claim it with `plan-state.sh begin-run <slug>` before changing anything. A refused
  claim leaves the run with its owner.
- A `paused:` note from a stop word needs the user's explicit resume. A paused
  always-pause action stays unapplied under **Needs your call**. Write a `resumed` row
  before continuing.
- Reuse every saved evidence file: skip the reviewers when their `evidence/lens-*.md`
  exist, and the synthesizer when `evidence/synthesis.md` exists. Reuse the baselines in
  `evidence/delivery.json`, and look up an existing PR/MR by branch before creating one.
- **Records saved before this skill existed** carry planning's full shape (implementation
  steps, Verification topics). Finish them under this skill's single grade and ignore their
  step ticks; the steps only restate the Accepted rows.

## Where outputs land

- **New skills follow the workspace's documented skill-storage convention** (its
  `CLAUDE.md` / `AGENTS.md`), e.g. `.claude/skills/<name>` plus a **relative**
  `.codex/skills/<name>` symlink. With none documented, write `.claude/skills/<name>` on
  Claude Code. On Codex, or when a Codex copy is wanted, a project-skill path is not
  promised: report it as a proposal with the path to verify.
- **Installed plugin skills are copied to the workspace and the copy is edited.** Never
  edit a plugin cache in place.
- **Mentor is the exception: never fork it.** A lesson routed to mentor (a mentor skill,
  playbook or principle) is applied only in mentor's own source checkout, under that
  repo's gates, and a new playbook there follows `playbooks.md` → **Adding a playbook**.
  Anywhere else, and for every capability gap, it goes to the mentor issue draft
  (Deliver step 8). Other plugins' skills keep the copy rule above.
- Inside this marketplace repo, edit `plugins/*/skills/` directly, under the repo gates.

## Boundary

One session, end to end, delivered as a PR: that is this skill. Harvesting many sessions
or a whole project in batches, with a ledger and headless runs, belongs to loom.
Planning or running forward work belongs to `planning`, whose end-of-run offer points
here.
