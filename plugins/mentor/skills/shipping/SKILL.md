---
name: shipping
description: Finish the current branch — clean-check, run /simplify, run tests, then push and open a PR/MR (or push to the branch's upstream), with the plan's Done review in the PR body. Standalone it asks for the test step and the target; inside a mentor plan run (the software playbook's deliver mode) it proceeds without asking and pauses only on always-pause items. Never force-pushes; never pushes to a protected branch without an explicit choice. Invoked by /mentor:ship, "ship this", "merge and push", "finish and ship", and by planning's software-change playbook.
---

# ship — Ship the current branch

## Host portability

Use a structured question UI when the host offers one; otherwise ask the same focused question directly and wait for the answer. If delegated agents are unavailable or prohibited, perform the required research, review, or implementation serially and retain the same evidence, scope, and verification contract. Treat Mentor helpers as optional host integrations: resolve them with `PLUGIN_ROOT` first, then `CLAUDE_PLUGIN_ROOT`; if neither is available, work from the repository's durable `.mentor/` artifacts and report any state action that cannot be performed safely. This rule overrides later host-specific tool names, preserving user choice and plan continuity across hosts.

Drives clean-check → `/simplify` → tests → **ship target** for the branch currently
checked out. No worktree machinery — the flow operates on `$PWD`'s repo and branch.

## Standalone vs inside a plan run {#plan-run}

Ship runs in one of two modes. This section is the whole plan-run contract; the steps
below are written for standalone ship, and a step marked `(plan run: #plan-run)` is
replaced by the bullet here:

- **Standalone** (`/mentor:ship` with no plan run active): the human chose to ship by
  hand, so Steps 4 and 5 ask, exactly as written.
- **Inside a plan run** — the [software-change playbook](../planning/references/playbooks/software-change.md)'s deliver mode called this skill
  for an approved plan whose stored state is `in_progress`. The approval was the human's
  one gate (AGENTS.md → Mentor core concept), so:
  - **Step 1 on-base:** cut the feature branch `git switch -c <type>/<slug>` without
    asking (local, reversible) and log it. An open PR on this branch that is **not**
    this run's work is always-pause: stop and ask.
  - **Step 2 dirty tree:** a dirty path the plan's steps account for is committed with
    the step's message; a path the run cannot attribute is always-pause — stop and ask.
  - **Step 3 out-of-scope files** from simplify: include in-scope only, log the rest as
    a `review?: needed` row. Never "include all" without a human. This pass runs even
    when the software-change playbook's **Cleanup before the last grade** run rule
    already ran one.
  - **Step 4 tests:** no question. Run the plan's Definition of done commands (the
    playbook's overlay, the constitution, or the Step 4 ladder), or apply
    `planning/references/verifier-contract.md` → **Evidence reuse**, rechecking
    eligibility after `/simplify`. A failure **stops the ship** — there is no "Ship
    anyway" inside a run; it re-enters the run's re-plan path.
  - **Step 5 target:** no question. **5A** (push the feature branch + open the PR/MR).
    Push to the base or a protected branch is always-pause.
  - **PR body:** the plan's `## Done review` plus the decision log grouped by use case,
    `review?: needed` rows first (5A → **PR body under a plan run**).
  - **Step 6:** leave the plan state to the run, which closes it after merging's PR grade
    (Step 3.5; planning → After Proceed).
  - **Step 7:** the test-command save offer becomes a decision-log row, then hand back
    to the playbook, which invokes `merging` next.
  - Append a decision-log row for every choice made here.

Every rule below still applies in both modes except where a bullet above replaces it —
its questions, Step 1's on-base ask, and Step 2's abort, which inside a run commits the
plan-attributed paths instead (Step 2's block still exits 1 on a dirty tree: commit them,
then re-run it). Failure-mode rows that ask (on-base, push rejected) follow the same
overrides.

## Step 1 — Context & summary

```bash
repo_root="$(git rev-parse --show-toplevel)"
branch="$(git -C "$repo_root" rev-parse --abbrev-ref HEAD)"
[ "$branch" = "HEAD" ] && { echo "ERROR: detached HEAD — check out a branch first." >&2; exit 1; }

# Base = the branch's upstream if set, else origin's default branch.
base="$(git -C "$repo_root" rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null | sed 's#^origin/##')"
if [ -z "$base" ] || [ "$base" = "$branch" ]; then
  base="$(git -C "$repo_root" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##')"
fi

# branch == base: no PR/MR can open (a branch cannot target itself) and every push here
# lands on the protected branch. Ask before Step 2 — never fall through to Step 5.
# An `if` block, not `[ … ] && echo`: as the block's last command the latter exits 1 on
# every normal ship, which reads as a failed step.
if [ "$branch" = "$base" ]; then
  echo "ON-BASE: $branch is this repo's default/integration branch"
fi
```

Render to the user: the branch, the base, and
`git -C "$repo_root" diff "origin/${base}"...HEAD --stat` (fall back to the
local `$base` if the remote ref is absent).

**Every question stands on its own** — this gate and every other one in this skill. The
user answers from the question screen alone, never sent to a file, a plan section, a
coined id or code, or an earlier turn to learn what the question means: name the branch,
base, and PR in the option itself, and say what each choice pushes and where.

**On the base branch.** If the block printed `ON-BASE`, standalone ship stops and asks
via `AskUserQuestion` before Step 2 (plan run: #plan-run):

- **Cut a feature branch from here and re-invoke (Recommended)** —
  `git switch -c <type>/<slug>`. Branch now, not later: Step 3 commits to
  whatever is checked out, so deferring means undoing a `chore(simplify)`
  commit on `<base>`.
- **Ship from `<branch>` anyway** — pushes straight to `origin/<branch>`, no
  PR/MR, no review. This binds Step 5: skip its question and go to **5B**.

5A is never offered here — `-o merge_request.target="$base"` from `$base` is a
self-targeting MR (GitLab answers `WARNINGS:` and opens nothing) and
`gh pr create --base X --head X` fails, both *after* the push has already landed
on the protected branch.

**`repo_root`, `branch` and `base` do not survive to the next step.** Every step below
is a separate Bash call, so re-run the block above at the top of any step that uses them.
This is not bookkeeping pedantry: `git -C ""` silently falls back to cwd, so an unset
`repo_root` looks like it worked, while an unset `base` turns `origin/${base}...HEAD` into
a fatal `ambiguous argument` — which reads downstream as "the feature touched no files"
and makes every file look out-of-scope.

**Branch-ownership check** (GitHub + `gh` only — skip silently when `gh` is
absent, the remote isn't GitHub, or the call fails; never block on it):

```bash
# Re-derive: Step 1's block was a separate Bash call and its variables are gone. An empty
# $branch would make `gh pr list --head ""` match EVERY open PR in the repo — a false alarm
# that stops a legitimate ship while never checking this branch at all.
repo_root="$(git rev-parse --show-toplevel)"
branch="$(git -C "$repo_root" rev-parse --abbrev-ref HEAD)"
command -v gh >/dev/null && git remote get-url origin 2>/dev/null | grep -qi github && \
  (cd "$repo_root" && gh pr list --head "$branch" --state open \
     --json number,title,url 2>/dev/null) || true
```

If an open PR already exists for this branch, show it and ask via
`AskUserQuestion` whether that PR is **this session's work** (pushing more
commits onto your own PR is normal — continue) or **unrelated** (stop: shipping
would inject these commits into someone else's PR; recommend cutting a fresh
branch from `$base` and cherry-picking). Catching this here is cheap; catching
it after the push means a cherry-pick/branch-reset recovery.

## Step 2 — Pre-flight clean check

Run the clean-check and untracked-baseline script in
[references/git-recipes-and-failures.md](references/git-recipes-and-failures.md#step-2--clean-check-and-untracked-baseline-script).
It re-derives `repo_root`, `branch`, and `base`, blocks only on tracked/staged/unmerged
dirt (`--untracked-files=no`), prints a marketplace-publish hint when dirty changes on
`$base` belong to one plugin in a marketplace repo, and records pre-existing untracked
paths to a deterministic `/tmp` baseline file (never `.mentor/`).

One exception worth a question: if an untracked path sits under a directory that also
appears in `git diff --name-only "origin/${base}"...HEAD` ("forgot to `git add` the new
module"), ask via `AskUserQuestion` before continuing (plan run: still asks — always-pause,
playbook §3). Otherwise report untracked paths and continue; never `git add` them.

**Abort means abort (standalone).** (plan run: #plan-run) Never branch, stage, commit, or
stash on the user's behalf to clear Step 2 — Step 3's auto-commit applies narrowly to files
`simplify` itself just touched in this turn, never to pre-existing dirty work here.

## Step 3 — Run `/simplify`

Invoke `Skill(skill="simplify")` **in this thread** (a Claude Code built-in; if
unavailable, do a quick review of the branch diff yourself instead). It fans out its own
review agents. While they run, standalone shipping ends the turn and lets the harness
re-invoke you when they report. Inside a plan run, follow planning → **Wait for
delegates**. A `Bash true` poll burns a whole turn and returns nothing.

That fallback is for simplify being **unavailable**, not for skipping it. If a standing
instruction in this environment seems to block simplify's own review agents, ask the user
once, in one line, whether to let simplify run (plan run: do not ask — do the solo diff
review and log a row). Either way, a solo diff review is reported
**as** a solo diff review — reporting the substitute as though this step ran turns a
judgment call into a false green.

Keep the /simplify call in-thread: a wrapping `Agent` delegate commits its own result and
returns 'done', so the clean check, out-of-scope question and Step 4/5 gates never run.
(why: `references/rationale.md` → **Step 3 — why /simplify stays in-thread**)

After it returns, re-run the clean check including newly created untracked files using the
scope-diff script in
[references/git-recipes-and-failures.md](references/git-recipes-and-failures.md#step-3--post-simplify-scope-diff-script)
(it subtracts Step 2's `/tmp` baseline using `ls-files --others --exclude-standard`,
failing open with a warning if the baseline is missing):

- Every dirty file in the feature scope: **auto-commit without prompting** —
  `chore(simplify): refactor before ship` — and surface `git diff HEAD~1 --stat`.
- Any file outside the feature scope: show the list and ask via `AskUserQuestion`: include
  in-scope only (Recommended) / include all / abort (plan run: #plan-run).

**Re-entry.** simplify runs its own numbered steps and its own agents, and it runs
long — dozens of tool calls, all of them someone else's flow. When it returns you are
back in **this** skill at Step 4. This is the seam where ship's tail gets dropped:
the next action is Step 4's question, never a `git add`/`git commit`/`git push` you
compose yourself. Standalone, Steps 4 and 5 are both `AskUserQuestion` gates; skipping
them means the user never chose whether to test, and never chose where the branch goes.
(plan run: #plan-run)

## Step 4 — Conditional test step

**Standalone: ask this together with Step 5's ship target, in ONE `AskUserQuestion`
call carrying both questions.** (plan run: #plan-run) They are independent — whether to run tests does not change where the
branch goes — and both must be answered before the push either way, so splitting them
into two calls costs a round trip and buys nothing. Resolve the test command first (the
ladder below), because the question has to name the command that will actually run.

Question 1: "Run the test suite before shipping?" — Yes (Recommended) / No.
Question 2 is Step 5's, verbatim from the JSON there.

Two cases still ask separately, and both are about the answer arriving too late to be
useful: when `branch` = `base`, Step 1's on-base question already bound the target, so
only the test question remains; and when the test run **fails**, its follow-up ("Stop
and fix / Ship anyway") has to come after the failure, which no combined call can
anticipate. In that second case, a target answer already collected stays valid — do not
re-ask it.

**Per-repo override first** — auto-detect guesses wrong in monorepos (a root
`npm test` can proxy to an unrelated workspace), so an explicit setting always
wins:

```bash
repo_root="$(git rev-parse --show-toplevel)"   # re-derive: separate Bash call (see Step 2)
jq -r '.test_command // empty' "$repo_root/.mentor/config.json" 2>/dev/null
```

Non-empty → use it verbatim and say so. Otherwise **auto-detect from the repo
root:**

| Match | Command |
|---|---|
| `package.json` with `scripts.test` | `npm test` |
| `pyproject.toml` declaring pytest OR `pytest.ini` | `pytest` |
| `go.mod` | `go test ./...` |
| `Makefile` with a `test:` target | `make test` |

Pick the first match and tell the user which command will run, adding the hint
`(override with "test_command" in .mentor/config.json)` so the key is
discoverable where the misfire happens. If none match, ask the user for a
command (plan run: #plan-run — no question; log the missing command as a row)
(explicit empty input = skip) — and keep that answer, because **Step 7
offers to save it**. A repo with no `package.json`, no pytest, no `go.mod` and no
`Makefile` test target will miss the table on every future ship too, so the branch
that costs the user a question is the one branch that currently learns nothing.

Before asking, grep the repo's own docs under `$repo_root` — `CLAUDE.md`,
`AGENTS.md`, and any `.claude/rules/*.md` — for a stated test/check command; a
repo that misses the table above often still writes its command in prose.
Surface a hit as a candidate, naming the file it came from, and let the user
confirm or replace it before running anything — the table's matches are
mechanical, prose is not. A confirmed hit counts as hand-supplied for **Step
7**: it still gets the `test_command` save offer, so the next ship in this repo
reads the config instead of re-deriving it from prose.

Run it inside a subshell, re-deriving `repo_root` in that same Bash call:

```bash
repo_root="$(git rev-parse --show-toplevel)"   # re-derive: separate Bash call (see Step 2)
(cd "$repo_root" && <the resolved command>)
```

Monorepo test commands routinely start with their own `cd` into a workspace, and cwd
persists across Bash calls — so a bare `cd apps/web && npm run test:e2e` leaves every
later block running one directory down, where `git add CLAUDE.md` fails with `pathspec
did not match any files`. The parentheses confine the move to the test run.

On failure, standalone ship asks: "Tests failed. What now?" — Stop and fix (default,
exit 1) / Ship anyway. (plan run: #plan-run)

## Step 5 — Choose the ship target (mandatory)

Standalone, both answers must exist before any `git push`: Step 4's test answer and
this step's target answer. Step 4 issues them as one call carrying both questions; the two-call
form is still valid (and is what the exceptions there fall back to). Either way, if you
cannot point at both answers in this transcript, you skipped a step — ask now. Prose selects no option: "ship it",
"lgtm", "ok all pass, let's ship and deploy" answer neither question, however much
they sound like a go-ahead. Everything up to here is local and reversible; the push
is not. (plan run: #plan-run)

Standalone, the human picks the target. Substitute real values before emitting the call:

```json
{
  "question": "Where should '<branch>' go? It adds <ahead> commit(s) on top of <base>.",
  "header": "Ship target",
  "options": [
    { "label": "Push + open PR/MR (Recommended)",
      "description": "Push '<branch>' to origin/<branch> and automatically open a PR/MR into <base>. The remote <base> is never touched." },
    { "label": "Push to upstream",
      "description": "Push '<branch>' to its upstream (origin/<branch>) with no PR/MR. Use when the branch IS the integration branch." }
  ]
}
```

(`ahead` = `git rev-list --count "origin/${base}..${branch}"`, falling back to
the local base ref.)

**Not asked when `branch` = `base`** — Step 1's on-base question already chose;
go straight to 5B. (That is the case where Step 4's combined call carries only the
test question.)

### 5A — Push + open PR/MR

Resolve the explicit repository root, branch, base, title and body-file inputs, then
follow [references/open-pr.md](references/open-pr.md).
Re-derive root/branch/base in each shell call as Steps 2–3 do: use `origin/HEAD`, falling
back to the current branch when unset.
For a single-commit GitLab MR, use the commit subject; otherwise use the branch as
title, because a multi-commit branch's latest subject is often Step 3's `chore(simplify)` commit.
For standalone GitHub, pass an empty title/body-file to retain `--fill`; under a plan
run, prepare the body below first.

**PR body under a plan run.** Retrospectives use
[their own template](../retrospective/references/pr-body.md) instead. Write the body to a temp file first: the plan's
`## Done review` (per scenario: expected, observed, evidence; the runbook or
`Runbook: n/a, merge is self-contained`; leftovers), then the decision log grouped by use
case with `review?: needed` rows first. Evidence cited `local: .mentor/…` stays a local
path — say in the body that it is not uploaded. Pass the plan title as `title` and
this file as `body_file`; on GitLab without `glab` the transport opens a title-only MR
and names this file for the user to attach (see
[rationale](references/rationale.md) → **Step 5A — GitLab review bodies**).

### 5B — Push to upstream

Push with `git -C "$repo_root" push -u origin "$branch"` (re-deriving `repo_root` and
`branch` in the call). **Never force-push.** If either 5A or 5B is rejected, distinguish
`! [rejected]` (non-fast-forward: offer `pull --rebase` + retry or stop) from
`! [remote rejected]` (server hook / protected branch: cut a feature branch, redo via 5A,
and reset `$base` to `origin/$base` if on `$base`). Full script and recovery rules:
[references/git-recipes-and-failures.md](references/git-recipes-and-failures.md#step-5b--push-rejection-recovery).

## Step 6 — Close the plan's state (post-ship)

(plan run: #plan-run)

A successful ship means the plan's tasks are done, and a shipped plan left
`in_progress` reads as unfinished work to the next session that lists plans.
Resolve `<topic>` from what **this session actually worked on**: the plan file
it followed (`.mentor/plans/<topic>/plan.md`). If the session worked through
more than one plan, run the snippet once per topic. **If you cannot name the
topic from this session's own work, skip this step entirely — never guess**
(e.g. from the newest `plan.md` on disk: it may belong to a different,
unfinished workstream, and closing it would bury live work). Run this only
after the push actually succeeded; it never blocks the ship report.

```bash
plans_dir="$(bash "${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}/hooks/plan-state.sh" dir --plans)"
[ -n "$plans_dir" ] || { echo "ERROR: Mentor plans directory unresolved — set PLUGIN_ROOT (or use the Claude compatibility fallback) or derive the repository .mentor directory" >&2; exit 1; }
if [ -d "$plans_dir/<topic>" ]; then
  stored="$(jq -r '.state // ""' "$plans_dir/<topic>/.state.json" 2>/dev/null)"
  case "$stored" in
    implemented|superseded) echo "<topic> is already $stored — left as is." ;;
    *) bash "${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}/hooks/plan-state.sh" set <topic> implemented ;;
  esac
fi
```

Guard on the directory rather than letting it fail: `set` exits 1 with "No such
plan" when the plans dir exists but the slug doesn't — a topic that never got a
`plan.md`. Don't invent a slug to satisfy it.
`set implemented` replaces the note, which clears any stale failure reason; `set` has no
downgrade guard, so read the state first and skip a plan already `superseded` (a split
parent) or `implemented`.

## Step 7 — Point at the merge tail, and stop

(plan run: #plan-run)

**Stop here.** Ship's job ends at the open PR/MR. Emit one line naming where the tail
lives: **GitHub + `gh`** → `Watch CI and merge with /mentor:merge`; **any other host**
(including GitLab / self-hosted GitLab) → `Watch the pipeline and merge at <URL>` (say
plainly that the tail is manual on this host).

Then run the post-ship checks in
[references/post-ship-checks.md](references/post-ship-checks.md) in this exact order:

1. **First — offer to save a hand-supplied passing test command** as `test_command` in
   `.mentor/config.json` (only after push; state that it is committed and ship will not
   commit it; merge via temp file and ensure `.mentor/.gitignore` on create).
2. **Marketplace repos:** report any plugin with commits after its last manifest bump as
   shipped-but-unreleased (`scripts/marketplace publish`).
3. **Deploy artifacts:** on feature branches (`$base != $branch`), report any touched
   deploy artifact path in one line (and name any repo-local deploy/verify skill/command)
   without deploying or invoking it.
4. **Never watch CI here:** do not poll `gh run` or `sleep`; if the plan's `Done when:`
   requires green CI, report it as **outstanding on the merge tail** for `/mentor:merge`.

## Failure modes

See [references/git-recipes-and-failures.md](references/git-recipes-and-failures.md#failure-modes)
for the complete recovery table (detached HEAD, on-base, dirty tree, out-of-scope
simplify edits, unconfined `cd` in tests, push rejections, existing PR, marketplace release
status).
