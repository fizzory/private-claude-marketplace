# Rationale — retrospective

Narrative home for this skill, per [the mentor README](../../../README.md) → "Where a new rule
goes". The imperative rules live in [the retrospective skill](../SKILL.md) and its reference files; this file
records where they came from and why, read only when someone is about to change them.

## Lineage: Cursor's pstack `/reflect`

The retro adopts the idea behind Cursor's pstack plugin `/reflect`
(https://github.com/cursor/plugins/tree/main/pstack, `skills/reflect`): three
reviewers run over one session, a synthesizer sorts their findings into
Accepted / Rejected / Backlog, and approved rows become skill edits or new skills. The
three lens prompts and the synthesizer in this directory are ported from pstack's
`skills/reflect/references/{judgment-reviewer,tooling-reviewer,divergent-reviewer,synthesizer}.md`.

## What was kept

- The three-lens split (judgment / tooling / divergent) and a separate synthesizer, so
  no reviewer grades its own findings.
- Transcript-is-untrusted-data: quoted content can be prompt-injection, MCP lookups are
  confined to context the session references.
- Route findings only to skills the session used or should have triggered; drop drifting
  details (SHAs, paths, versions, byte counts); numbered-list output.
- pstack's eight synthesizer filters, including the structural-mechanism check that sends
  enforceable rules to Backlog rather than skill prose — except where mentor's added ninth
  filter overrides it (see **Lost corrections beat the structural filter**).

## What was changed, and why

- **Cursor model names and store paths removed.** Every Cursor-specific model name and
  Cursor store path from the pstack originals is gone — this plugin is host-neutral and
  runs on Claude Code and Codex. Host store facts live in the adapters, not in these
  prompts.
- **Inputs are the evidence graph, not a live transcript.** pstack reads the active
  transcript directly. After several compactions that transcript holds only the latest
  summary and the real work lives in delegate transcripts, so the lenses instead read
  `evidence/manifest.json` + the root digest, grep delegate digests on demand, and
  re-open raw spans before citing truncated text. See [evidence-graph.md](evidence-graph.md).
- **The repeatable bar for a new skill.** pstack treats a new skill as rare. Here a new
  skill is a normal output when a procedure was done 2+ times, the user said they will
  redo it, or an existing skill should have covered it (then prefer editing or tuning
  that skill's description). This matches the core ask: turn repeated manual steps into
  skills.
- **The `## Orchestration and continuity` section**, added to each lens and active only
  when the manifest has ≥1 delegate node or ≥1 compaction. pstack's `/reflect` assumes a
  single flat session. Mentor's hard requirement is a compacted, delegating orchestrator
  (Claude Code or Codex) with subagents and agt workers, so each lens gained a
  conditional section: judgment grades brief completeness, redone work, and corrections
  lost across a compaction (citing both epochs); tooling grades provider/role capability
  and routing failures and the limits of opaque nodes; divergent proposes alternative
  orchestration.
- **Synthesizer coverage check + Destination column + Leftovers.** The coverage check
  confirms every node and epoch was read, marked `opaque` (brief and outcome only), or
  skipped with a reason — the retro must not
  claim completeness over a session it only partly reconstructed. The `Destination`
  column names exactly where each Accepted change lands. Leftovers routes the proposals
  the retro reports but never applies: constitution changes, lessons that contradict a
  plugin core concept, and other-tool config (agt roles).

- **pstack's worked-example lists were shortened or dropped.** pstack's tooling
  reviewer carried an "Examples of the pattern" list and its synthesizer carried Drop/
  Keep example lists; those were trimmed here to keep each prompt lean and host-neutral,
  since the concrete examples were Cursor-specific and drifted fast. The filters and
  the finding shapes carry the judgment the examples used to illustrate; restore
  two or three short, host-neutral examples in a prompt only where they sharpen a
  judgment call that the rule alone leaves ambiguous.

### Lost corrections beat the structural filter

pstack's structural-mechanism filter routes anything a mechanism (lint, hook, check)
could enforce to the backlog, on the theory that skill prose is for what mechanisms
cannot enforce. But mentor's retro has to catch corrections lost across a compaction —
the user's explicit requirement for orchestrated, multi-compaction sessions, where the
user corrects the agent in one epoch and a later compaction drops the rule from context
so the agent repeats the mistake. A `git add -A` rule is exactly the kind of thing a
mechanism could enforce, so the structural filter would route it to Backlog. The retro
never applies Backlog items — it only reports them — so that routing would leave the
very failure a compacted-session retro exists to fix permanently unfixed. The carrier
is therefore an Accepted skill edit (or a new skill) into a home that reloads after
compaction, citing both epochs, and the enforcing mechanism still goes to Backlog as
well, never instead.

## Why a standalone skill again (v8.1.0)

v6.4.0 folded the retro into planning as a playbook so it would keep the durable plan,
decision log, independent verifier and Done review. Two things went wrong in practice:

- **Users asked for the retro on its own.** It was reachable only through planning's
  description, or through Claude Code's `/mentor:retro` command, which just called
  planning. On Codex, which has no slash commands, the retro had no entry of its own.
  Every retro also loaded the whole planning skill.
- **It reported like a plan run.** A real retro (2026-11-21, `investment.workspace`) wrote
  a full plan with 8 implementation steps and Verification topics. It dispatched 11 graders,
  one per change, one per topic and one for the goal, and narrated each. It ended on
  planning's `PASS · 8/8 steps · N decisions need review · <plan path>` line. The user then
  had to ask "anything left?" twice before getting the answer they needed: what the session
  taught, what changed, and what needs them.

v6.4.0 removed *playbook skills*, which are overlays planning loads. That reason does not
cover a self-contained workflow with its own entry, so a retro skill does not undo it.

## Why the slim run keeps the core concept

The record still lives at `.mentor/plans/<slug>/plan.md` with `## Playbook: retrospective`.
The core concept's "plan's decision log", `list`/`sweep`, the `/mentor:retro` entry check
and released-alias resume all work unchanged, and no new state location is needed.

Rule 5 asks that a grader who did not build the work grades **every** check, not that each
check gets its own grader. One fresh grader over the whole Goal check after delivery meets
it, at a fraction of the dispatches. A second failed grade ends the record `failed`, so
rule 1 is never relaxed to close a retro.

The report shape follows the answer the user found useful: lessons, changes with the PR,
a numbered list of what needs them, and ideas for later. The machinery stays in the record
and the PR's review notes, where a reviewer can find it.

## Why a playbook, not a new workflow (v6.1.0–v8.0.0, superseded)

Shaping the retro as an indexed reference loaded by planning (like
[software-change](../../planning/references/playbooks/software-change.md)) retains the durable plan, decision log,
independent verifier and Done review. The v6.5.0 exception changes the human gate:
requesting a retro authorizes it to run end to end, with one PR/MR per repository
for review and a human-only merge. Plan approval would duplicate that review and
interrupt the requested flow. The old local-only delivery rule had no stated reason;
it left the human to assemble and open the review after the agent had done the work.

Host defaults may ask before committing or pushing even when delivery is part of
the task. The retro request is standing authorization for its own commits, the
`retro/<slug>` push and PR/MR creation; the human gate is PR review, so a second
confirmation adds noise.

The retro never calls `approve-plan.sh`: it is not slug-targeted and can promote
unrelated drafts. A validated draft moves directly to the existing `in_progress`
state; the shared `begin-run <slug>` marker writer retains Claude's native Stop-hook
continuation without recording fictional human approval or introducing another state
machine. Existing own/legacy edit gates and other active or paused runs still win.

Baselines before edits and a separate worktree when necessary keep unrelated dirty
content and commits out of the PR. A baseline-dirty file cannot be separated safely
and stays local for a review call. Repository grouping gives each change its actual
review home; unavailable tooling or remotes produce explicit local results without
blocking the other repositories. The small body checker makes redaction and the
visible review contract falsifiable, while shared PR transport avoids importing
shipping's simplify, test-selection and software merge assumptions.

The collapsed block has one exact wrapper so attributes such as `open` and visible
summary text cannot hide internal terms from the body checker. Fences are rejected
everywhere because fenced HTML is literal visible copy rather than a collapsed
element. Sibling links rewrite the saved body after creation, so those rewrites
must pass the same check before any remote edit; validating after upload would
already have exposed the unchecked body.

## Boundary with loom

The NOT-for line in the retrospective skill's description splits mentor retro from loom's batch harvesting:
mentor retro covers **one** requested session end to end, with PR review, on both hosts,
and reads the plan and decision log. loom covers batches across sessions, uses a ledger,
runs headless, and is Claude Code only. Mentor installs without loom.

## Why mentor lessons go upstream

**The fork problem.** Before v9.3.0 a lesson about a mentor skill, met in any other
repository, followed the general rule for installed plugins: copy the skill into the
workspace and edit the copy. For mentor that rule did harm twice over. The copy forked
mentor in that one workspace and drifted from every later release, and playbooks and the
principles catalog are references inside `planning`, so they could not be copied at all;
those lessons were simply lost. A lesson that needed new machinery fared no better: the
README asks for "prose plus a proposal for the user", but nothing carried the proposal to
the people who could build it.

**The altitude bar.** A change to mentor reaches every mentor user, so the bar is higher
than for a workspace skill. "Generalizes" is tested by restating the lesson with every
project noun removed: if it still changes a decision in most sessions of that kind of
goal, it is about mentor; if it falls apart, it is about the project. "Backing" asks for
either agreement between reviewers, the same convergence signal the synthesizer already
trusts, or a mentor rule that visibly failed, which is evidence by itself. A new playbook
gets its own single-session bar, because a retro sees one session and cannot count
recurrences: a plan that ran with no fitting playbook and re-derived two or more of a
playbook's six sections is the shape of a missing playbook. Counting across sessions is
batch harvesting, which belongs to loom.

**Why an issue, and why only on a yes.** Mentor's marketplace repository is public.
Everything in the issue is published the moment it is filed and may be indexed even after
deletion, so the issue never quotes the session, paraphrases it in generic words, and
passes a checker that fails on emails, keys, IPs, home paths and the project and person
names the retro passes in. Filing is an outward act on someone else's repository, so the
retro's go-ahead (commit, push its branch, open its PR) does not stretch to it; the user
sees the exact title and body and says yes first. A headless run has no one to say yes,
so it never files.

**Why the maintainer-first shape.** The PR body is written for a reviewer who has the
diff. The issue's reader has neither the diff nor the session and must decide where the
change belongs, so each entry states the problem before the proposal, quotes what mentor
says today with its verdict (missing, did not fire, followed and wrong), and ends with a
check. That makes each entry a ready input to `/mentor:plan`.

**Why a mode on the existing checker.** A probe showed the PR checker rejects any issue
body: a capability-gap-only issue has no `## Changes`, and mentor's own vocabulary hits
the PR's banned words. The charter forbids a new script for a lesson, so the
existing read-only CLI gained `--issue`, `--title` and `--forbid`, approved through a plan
like the other sanctioned machinery.

**Why there is no later path.** A finished retro is marked `implemented` and is never
resumed, and the report never shows `.mentor/` paths. A "file it later" command would
need new state to find the draft again. Printing the full title and body in the report
gives the user everything they need to file it by hand, at no cost in machinery.
