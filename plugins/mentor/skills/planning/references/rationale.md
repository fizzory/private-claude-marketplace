# planning — rationale

Why the rules in `SKILL.md` are shaped the way they are: the failure each one
prevents, the mechanism behind it, and the incident that produced it.

**Read this only when you are editing `planning/SKILL.md`, or when a rule there looks
wrong and you are about to work around it.** It is deliberately not part of the skill's
own context — every one of these passages was once inline, re-read on every plan run,
to explain something that only matters when the rule itself is in question.

Each section is anchored so `SKILL.md` can point at it directly.

## Plan-file continuity — early drafts, feedback, and tracked writes

The plan-file tracking session found that research and decision-making could outlast
the context window before Step 4 created a file. The session wrote an early plan by
hand to avoid losing those findings. Step 2 now runs the reuse scan and `start` before
research, then writes a skeleton with a title, Rev 1, Context, Research notes, and the
Decision log. Findings and decisions land incrementally in that same file; Step 4
completes its approval sections. Strict `verify` still begins at Step 4 because an
intentional research skeleton does not yet have the Goal check or implementation
predicates it requires. An abandoned skeleton remains a discoverable draft, without
adding a cleanup question to the flow.

Moving the reuse scan earlier retains its ownership boundary: an obvious same-topic
draft can continue only when this worktree owns it or it is unowned. Reading its
existing plan and sidecar note preserves earlier decisions and rejection feedback;
`start` is idempotent but stamps ownership, so it is not permission to take another
worktree's slug. The stable path also gives a retrospective's evidence an existing
record directory before its reviewers run.

The same review found that **Keep planning** revised the file without retaining the
user's feedback. A `kept` decision-log row now records that feedback, including change
requests returned through Other. The Rev line on the answering revision identifies
the resulting content; the row explains why it changed. Both remain on disk if the
session compacts or resumes before the next approval answer.

Content hashes introduced a second continuity problem: Write/Edit hooks cannot see
shell writes, and hosts without hooks cannot observe any model write that way. A
mentor-authored PASS row would then look like an outside edit when `tick` checked
drift. Explicit `record-write` immediately after each mentor write covers every host
and write mechanism, and is harmless when a hook already recorded the same bytes.
The run therefore orders its writes as save `verdicts/step-N.md` → PASS row →
`record-write` → `tick`.

The pre-edit `drift` check and a read of changed content protect changes that arrived
since the last tracked write. Recording the hash merely to dismiss a notice would
hide those bytes without incorporating them; only an actual mentor write establishes
the new baseline. When helpers are unavailable, the skill's existing artifact fallback
still applies and reports the state action it could not perform.

## Step 0 — the armed-gate check

(The `dir` guard comes first on purpose: outside a git repo, `dir` echoes the
`_no-repo` fallback path — never one ending in `/.mentor` — so `gate`'s `RELEASED`
there is never mistaken for "not armed inside a repo"; the `case` simply has no
branch to match and prints nothing. Inside a repo, `gate` already resolves this
worktree's own marker or the legacy repo-global one, so this check needs no
`--git-common-dir`/`--show-toplevel` handling of its own.)

The equality is **strict**: only the exact `ARMED` token counts as armed for this
check. `ARMED_ELSEWHERE` — a sibling worktree's marker is live, an independent gate
that does not block this one — reads as **NOT ARMED here**, same as `STALE` or
`RELEASED`. `STALE` reading as NOT ARMED is a **deliberate flip** from the old bare
`[ -f marker ]` check: a marker file merely *existing* used to read as armed no
matter its age, but a `STALE` marker is past the self-heal window and
`plan-gate.sh` no longer enforces it — treating it as armed here would make this
check stricter than the gate it is checking.

When the gate is not armed here (an advisory host, or `STALE`/`RELEASED`/`ARMED_ELSEWHERE`),
planning continues and says plainly that no host-level edit gate is active. Sending the
user to `/mentor:plan` would loop on hosts that have no facade.

Do **not** run `begin-plan.sh` yourself to patch this up — arming the gate is the
command's job, not this skill's, and the command carries the foreign-marker handling
a bare script run would skip.

## Step 2 — why searching `.mentor/` needs `sweep`, not a grep

**`.mentor/` is gitignored — a recursive `grep` can miss it, even aimed straight at the
dir.** `hooks/lib/state.sh` writes `.mentor/.gitignore` as `*` + negations (only
`.gitignore`/`config.json`/`constitution.md` are un-ignored), so a gitignore-aware search
returns a clean "no hits" for a standing instruction — an earlier decision, a recorded
rejection — kept anywhere under `.mentor/plans/`, whether the search scans the whole repo
or `.mentor/` alone. A bare relative path is also wrong in a
linked worktree, which shares the MAIN repo's `.mentor/` (what `plan-state.sh dir`
resolves) rather than having its own.

The mechanism is the **traversal root**, not a missing flag — worth understanding, because
it decides what the fix has to be. Ignore rules apply only while **grep itself** is
walking, and a grep collects the `.gitignore` files at or below its own root without ever
walking *up*. So a search rooted at the repo root or at `.mentor/` finds nothing, while
one rooted at `.mentor/plans/` happens to work — which is exactly why the command that
used to sit here *looked* fine. It is also not a quirk of one machine's toolchain: the
Bash tool's shell carries a `grep` **function** routing to Claude Code's own bundled ugrep
with `--ignore-files` already on, so `grep -r` over `.mentor/` returns a clean zero here
whatever greps are installed — and since that function is not on `PATH`, a check launched
as `bash foo.sh` gets a *different*, ignore-blind `grep` and appears to work. Never
conclude from "it worked in my test script" that it works where this is prescribed. Reaching for a "no ignore" flag is the wrong fix twice
over: those spellings differ per implementation (ugrep rejects the GNU one outright with
exit 2), so a flag only moves the failure to someone else's machine. Hand grep an explicit
file list instead — `find` walks, `grep` only reads — which is what `sweep` does, worktree
resolution included.

## Step 3 — why decision agents go out in rounds

On the repository-tags plan (2026-11-20), revising the plan after the user's answers took 7
decision-agent runs and 31 minutes of agent time. They went out in pairs, so about 20 minutes of wall
time, and one of them held up the run for 10 minutes. A round sends every
ready item at once, one brief per role and all roles in parallel, so the wait is the slowest brief, not
the sum of pairs. A `needs:` line waits for the next round instead of becoming a message to a running
agent, so no agent is redirected mid-task. Grepping the decision log first (bucket 1) keeps a settled
question from being briefed again. Effort, model and provider belong to the host's role
config, so a brief never overrides what the user set there.

## Step 4 — why verify is one call

A session was observed hand-rebuilding a different grep/awk one-liner for these checks on 5
consecutive revisions, never the same check twice, and the one revision that dropped the
table half is exactly where a table-adjacent defect landed. One helper call runs the same
checks every time. v6.0.0 added the fourth — a new plan must carry `## Goal check` and
`## Decision log` — because a plan without a done predicate gives the run nothing to stop
on, and a plan without a log leaves the human nothing to review afterwards. Legacy plans
already past `draft` are skipped, so released data keeps verifying.

## Step 6 — why the approval message is a pointer, not the plan

A plan already lives at `.mentor/plans/<slug>/plan.md`; pasting it verbatim at approval
adds a second complete copy to the conversation. Real plans run 160–400 lines, so the
`Write` payload plus the paste costs about two copies of the plan per approval turn,
plus one more paste per re-ask. Rewriting the whole file for small revisions adds
another full payload. Whole-section edits and the short pointer card keep the file
current without repeatedly carrying its full body through chat.

The card links to the absolute path because a session can move into a subdirectory.
The question repeats the repo-relative path and newest Rev because the question dialog
may be the only thing visible. An appended Rev changelog identifies the exact content
being approved and supplies the re-ask's change note for content revisions (not step ticks,
run-time log rows, or research notes and decision rows appended during Steps 2–3).

Auto-opening the file is only a convenience: remote users, phones, hosts without an
opener, and users who disable it still need a way to read the plan. `show plan` in
Other prints it once and re-asks the same question, preserving the existing three
options and leaving approval explicit. The Done review and grouped decision log can
be another large chat dump, so they stay in the file while the terminal verdict gives
counts and its path. A playbook that delivers the review in a PR body still does so,
because the PR is the deliverable.

## Step 6 — why there is one gate and three options

The approval is the only point where the human must answer (AGENTS.md → Mentor core
concept). *Proceed* starts the run; *Deliver plan only* is the one way to release the gate
without starting work; *Keep planning* stays a button because a listed option is one the
user recognizes on sight. Everything else — a change request, a plan-quality ask — rides
in "Other", and the question text names
them, because an option with no button is invisible unless something says it exists.

v6.0.0 removed the split row along with the split skill: an
oversized plan now moves isolated deliverables to `## Out of scope`, which needs no extra
machinery and keeps every plan approvable in one look.

Before v6.0.0 a fresh grep re-read the option table, because a conditional row was once
rebuilt wrongly from memory late in a session; with one fixed row there is nothing to
select.

## After Proceed — why the run keeps going on its own

Before v6.0.0 the main thread stopped after every phase and offered the next command by
name, so an overnight task needed a human at each boundary. The run now ends only at a
terminal state. Three things keep that safe: the Always-pause list stops anything
irreversible or outward-facing; an independent verifier grades every step so the builder
cannot declare victory; and the decision log records every choice so the human reviews it
afterwards instead of during. The re-plan limits (one per step, three per run) bound attempted
fixes. The Stop hook allows background waits and uses one prompt for the same stalled
plan or verdict content. This keeps native continuation from repeatedly waking the model
while a job is pending or the run cannot make progress.

## Retracting an approval — why each of the three steps is required

The `plan-state.sh set <slug> draft` line in the first snippet above is not optional
either. **Every** approval path — no-arg and `--deliver` — promotes the
plan's `.state.json` to `approved` before it exits, and `begin-plan.sh` touches only
the marker. Re-arm alone therefore leaves a plan recorded as `approved` behind a
closed gate: later sessions read the sidecar, not the marker, so one sees a green
light and starts implementing into a gate that denies its first write.

Two consequences to tell the user about while you do it:

- **The plan must be re-written before it can be approved again.** Re-running
  `begin-plan.sh` resets the marker's mtime, and `approve-plan.sh` refuses any
  `plan.md` older than the marker. This is the same staleness defense that stops an
  old plan being resurrected, and here it fires on the plan you just retracted. Any
  genuine revision (a Rev bump per Step 4) clears it.
- **Retraction is a pre-implementation act.** Effective state is the *more advanced* of
  the stored state and what the plan's `✅` step ticks imply, so storing `draft` on a
  plan that already has ticks is silently outranked — `plan-state.sh` even says so as it
  writes. If any step is ticked, work has already shipped: surface that to the user as a
  rollback decision (revert the work, or keep it and re-plan the remainder) instead of
  quietly writing a state that will not take.

## Host portability — why a "sent a message instead" reply is the answer

Some hosts return a marker such as "the user sent a message instead" in place of an
option pick, and the user's actual reply arrives in the next turn. In one plan run five
approval asks in a row (revisions 3 to 7) came back with that marker. Three times the
agent told the user their reply "hasn't come through", and each time the user's change
request arrived right after. The approval rule ("Prose selects no option") was right
about consent, but it read as "the reply was lost". The fix keeps the consent rule whole
(a message never approves) and removes only the false claim: a change request is made
and re-asked, a bare assertion of approval is re-asked, and neither is reported as lost.
Source: issue #11 item 3.

## Software-change research — why each persona's sign-in channel is cited

A gap review of one draft plan found its permission scenario built on a machine-only
role: a person could not select that role, and its application tokens could not call
the RPC in question. Planning had already designed a grant migration for that persona,
which was then dropped along with the rollback hazard it carried. Previewing's rule to
check each hop against its emitter's guard is about drawing guards correctly; it never
asked planning to prove the persona can reach the endpoint at all. Citing the sign-in
channel with `file:line` during research makes that a fact settled before the plan is
written. Source: issue #11 item 2.

## Software-change run rules — why new UI is designed through interface-design

Until 2026-12-14 a plan step built its UI however its builder chose. `interface-design`
ran only in audit mode, before the step's grade, and only when the plan asked for its
principles. A plan that never named them got no design guidance, and one that did got a
build first and the principles second, so the principles arrived as fixes or leftovers
rather than as the design. The owner asked for plans to design new UI through design
mode instead (2026-12-14).

Five limits keep the rule inside a step's approved scope and in view:

- **New surfaces only.** The skill defines design mode as a UI that does not exist yet.
  Refactor mode reworks a whole existing surface to the principles, which is scope creep
  inside a feature step.
- **UI only.** Design mode's own scope rule lists routing, data, permissions and shared
  components as *needs a plan*. Inside a run the approved plan already covers those, so the
  step builds them, and only an item the plan does not cover goes through the audit
  rule's fix-or-leftover triage.
- **The approved UI wins.** A previewed mockup or a use case's screen is part of what the
  human approved. If design mode overrode it, the run would ship a screen nobody approved,
  and no log row would say so. An accessibility guard is the one exception (owner decision,
  2026-12-14). `interface-design` ranks its guards above everything, and the mockup is
  audited against the principles only when the plan asks for them. So an approved mockup
  can break a guard, as the hover-only hint in previewing's rationale (**Why the
  self-explanation audit runs on the mockup**) did. The guard wins, and each such change is
  its own row.
- **The audit keeps its own condition.** Design mode already audits and verifies its own
  result. That output is the builder's evidence and cannot stand in for an independent
  read (core concept rule 5), so a plan that makes the principles part of done still gets
  the separate audit before the grade.
- **The pass is logged, not briefed.** The rule applies the principles to UI the plan
  never asked about, so each pass is one decision-log row the human can review afterwards
  (core concept rule 3). Its self-check stays in that row rather than the verifier's brief.
  The contract lists what a brief carries, and a grader handed the builder's verdict
  tends to confirm it.

## Software-change build rules and review checklist — why they are ponytail's words

Before v9.4.0 mentor cut excess code mainly at the end of a run, in the `/simplify` pass.
The principles catalog had one general paragraph on small changes, and no builder's brief
carried it. The PR grade had a matching gap: a
real bug the diff caused was only logged when the plan's Goal check did not name it. The
owner asked for ponytail's principle and capabilities inside mentor, at the original's
quality (2026-12-25).

**Source.** https://github.com/DietrichGebert/ponytail, v5.4.0, commit `c018488`, MIT
licence (full notice below).

| Block in `playbooks/software-change.md` | Source | Difference |
|---|---|---|
| Build rules, §6 | `skills/ponytail/SKILL.md`, lines 19 to 44 | none |
| Review checklist, §4 | `skills/ponytail-review/SKILL.md`, lines 16 to 69 (its §1 to §3) | its first bullet is left out |

**Why word for word.** The original's published results belong to its exact wording: 53%
less code than no skill over 39 tasks, with a test left where the logic needs one 98% of the
time against 68%. A summary would need a benchmark of its own. The contract test pins the
hash of each block, so changing a word is a decision: update the pin and this section
together.

**What was left out, and why.**

- *Ponytail's intro and session switch.* A mentor step turns the rules on, not the user.
  Two of its sentences live beside the block instead: "the least new code" opens the rule,
  and "what you skipped or did not check" became the hand-back line.
- *Its lite and ultra levels.* Lite asks during the run and ultra questions the request
  after approval. Both break core concept rule 2.
- *The review's first bullet*, which picks what to review. The verifier's brief already
  names the pull request.
- *The review's intro and report format (§4).* The verifier has a fixed role and a fixed
  return block.
- *Its codebase map*, which a session hook builds from the names in the repo. It needs a
  shipped script, and mentor's research already names the callers, tests and files a step
  touches.
- *Its task board, savings and help screens, task-to-PR command and other hosts' adapters.*
  They display, package or repeat what mentor's own flow does.
- *Always-on rules, and review or audit commands outside a plan.* The owner chose mentor
  plans only (2026-12-25), so a quick edit outside a plan behaves as before.

**Why lines sit beside the build block.** The first option on ponytail's list is to
skip what does not need to exist. Inside a run the human already approved the steps, so that
option applies to how a step is built and never removes one. The hand-back line carries what
the builder left out, shortcuts included, to the only place the human reads afterwards, the
Done review.

**Why a checklist finding can block a merge, and when.** A `[GOAL]` stamp had to name an
unmet check, so a renamed field that crashes an untouched caller used to be a note beside a
merge offer. The three conditions keep the block narrow: a concrete case keeps out opinions,
the four kinds are the ones the original marks "must fix", and the third keeps an old bug from
pulling unplanned work into the run. The third first read only "introduced or exposed". In
the comparison with the original (2026-12-25) that let two half-finished bug fixes through:
each patched one caller and left the shared function broken, and the verifier found the rest
of the bug but only logged it, because it was already on the base branch. The original blocks
both, so a fix that stops at one caller now counts. The run cannot drop such a finding
itself, because the builder would then be grading its own work (core concept rule 5). One
dispute per pull request, settled by a fresh verifier, keeps a wrong finding from stalling
the run.

**Licence notice for both blocks.**

```text
MIT License

Copyright (c) 2026 DietrichGebert

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Verifier contract — why there is an After-merge grade

Every mentor grade used to end at the pre-merge PR grade, so everything after the merge
ran ungraded. In one run the plan required a quiet release slot and a named deploy
procedure for its production stage, and edited the feature's own smoke check. After the
merge none of the three happened; the release gate was a handful of health checks and
one page probe. The release also carried ten commits from three other authors whose
pages nobody checked, and the user had to ask twice for that commit breakdown. Merging
already walked and logged the After-merge lines, but logging a line is not grading it
against the plan. The grade runs only when the runbook has After-merge lines (the owner
chose this over grading every delivery, to keep code-only PRs free of the extra pass),
and since the merge has landed, its gaps become Leftovers rather than a re-plan. Showing
the shipped delta in a deploy line's pause question answers the commit-breakdown
question before anyone has to ask it. Source: issue #11 item 4.

## Verifier contract — why compiled grades get scratch-write access

A strictly read-only grader cannot run compiled or integration checks: the toolchain
needs somewhere to write. In one run a grader in a read-only sandbox could not create
Go's build cache and handed back; the same checks passed once caches pointed at
writable, ignored locations. Another Verification topic handed back over gitignored
fixtures the test runner generates itself. Each HANDBACK was a verdict on the
environment, not the code, and cost a re-dispatch. Scratch-write keeps the guarantee
that matters (the tracked tree is unchanged, proved by matching `git status --porcelain`
before and after) while letting caches, temp directories and runner-made fixtures be
written. It is the default for compiled grades because the brief writer otherwise has
to remember it every time. Source: issue #11 item 5.

## Deployment — why autonomous production needs a scoped grant and per-phase grades

The user asked for a playbook that always plans a safe rollout and, when the rollout is
safe, lets agents deploy to production without waiting. Safe means three checkable
properties: zero downtime, backward compatibility, and zero user interruption. Mentor's
core concept allows only the constitution to lift an always-pause item, and "Deploys and
production configuration changes" is on the built-in list. So the playbook does not lift
it. A constitution **deploy grant** does, using the same pattern as the merge grant. The
owner chose this (2026-11-22) over letting plan approval alone authorise a production
deploy, which would have needed an amendment to the pinned core concept.

The grant is conditional and scoped, not a blanket removal. A line that removed the
whole item would let an unsafe deploy through, which is the opposite of what was asked.
Scoping it to services and environments keeps a grant written for one service from
covering another.

A fresh verifier grades each phase, both before deploying and after its bake window,
rather than grading once at the end. In production a failed check is user-visible
damage, not a red test, so the independent grader (core concept rule 5) has to stand
between phases. A self-graded phase cannot use the grant for the same reason.

Rollback to the captured prior version is inside the grant. Without it, a breached gate
would leave production broken while it waited for a human. Fixing forward is not inside
the grant: a new deploy after a failure is an unplanned change, so it goes through
re-planning.
