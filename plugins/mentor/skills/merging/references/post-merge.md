# Post-merge run, After-merge walk, and After-merge grade

Read this reference when entering **Step 6** of `merging` after a merge actually landed
and Step 5's bookkeeping is durable.

## After-merge walk

When the plan's Done review carries a runbook, walk its **After merge** steps in order
once the merge landed:

- Execute a line only when it is not on the always-pause list; a deploy, a production
  config change, a data migration, or a message to people outside the session pauses with
  that line as the one question.
- A pause the user approves runs the line, which is then logged by its result; only a line
  left unrun stays `paused`.
- A deploy line's question also shows the delta it would ship, one row per commit
  (commit, author, change, time) from `git log <deployed-ref>..<merge-sha>`, where
  `<deployed-ref>` is the commit or tag that environment runs now (from the runbook, a
  release tag or the deploy tool; the merge's first parent when none is known, said so in
  the question), because a release can carry other people's commits and the user should
  not have to ask what goes out.
- Log a row per line (`PASS`, `paused`, or `FAIL`). Rollback lines are shown, never run,
  unless the human asks or a deployment-playbook phase gate breaches under a deploy grant.
- When the plan also selected the deployment playbook, run each deploy line under its §6
  Run rules (anchor, pre-phase grade, bake, gate grade), and under a deploy grant a safe
  line proceeds without the pause above.
- Inside a plan run Step 4 already set `implemented`, so a paused After-merge line leaves
  the state `implemented` and goes into the Done review's Leftovers.

## Post-merge base-branch run watch

Run only on the **"Merge now"** branch, and only after Step 5's bookkeeping is durable —
an `--auto` merge lands after this session ends, and a ten-minute block must never sit in
front of a state write.

A green PR run does not imply a green base run: the PR tested a merge preview, the base
tests what actually landed. When that gap keeps biting a repo, the durable fix is branch
protection, required checks, or a merge queue — this step reports, it does not fix.

- **Standalone:** ask once via `AskUserQuestion` — `"Watch <base>'s post-merge run? Yes (Recommended) / Stop here"` — because an unrequested ten-minute wait at the end of a session is worse than missing the result.
- **Inside a plan run:** do not ask; watch once when the Goal check or a runbook **After
  merge** line depends on the base run, otherwise log a `review?: optional` row saying it
  was not watched.

On yes, resolve the run **by the merge SHA**, never "newest on base" (a second merge can
land first):

```bash
# Derive both here: every earlier assignment died with its own Bash call.
pr="<the PR number from Step 1>"
base="$(gh pr view "$pr" --json baseRefName -q .baseRefName)"
sha="$(gh pr view "$pr" --json mergeCommit -q '.mergeCommit.oid')"
[ -n "$base" ] && [ -n "$sha" ] || { echo "ERROR: no base/merge SHA for PR $pr" >&2; exit 1; }
gh run list --branch "$base" --limit 10 --json databaseId,headSha \
  -q "[.[] | select(.headSha==\"$sha\")][0].databaseId"
```

(`--commit` is absent in older `gh`; filtering the list works everywhere.) Empty means the
run has not been created yet — wait once, retry once, and stop. Do not loop.

Then **one bounded `gh run watch <id>`, exactly as Step 2 does it** (`timeout: 600000`) —
one call, no poll loop around it:

- **Red:** name the failing job and stop: no triage, no rerun. Step 3's one-rerun budget
  is PR-scoped, and a regression on the base branch is a fresh working session, not a tail
  on this one.
- **Red on the same test Step 3 flake-verdicted:** that is not a second budget — it is a
  test that failed, went green on a rerun, and failed again on what actually landed, which
  is as easily a real failure the rerun masked as a flake. This is a pre-existing defect
  on `base`, not a check on this PR's own work, so its fix is work to build, never a check
  to run. Name it in your report as leftover work — `fix <test> flaky on <base>`, with the
  run URL — and stop there; no extra question. Another rerun would only re-roll it.
- **Green run and deploy artifacts:** a green run on `base` is when a deploy artifact
  actually goes live. Say so in one report line when the merged diff touched any of
  `**/supabase/functions/**`, `**/fly.toml`, `**/vercel.json`, `**/serverless.yml`,
  `**/.github/workflows/deploy*.yml`, `**/k8s/**`, `**/kubernetes/**`, `**/helm/**`, or
  `**/terraform/**` — deploying is separate from merging. Never deploy it here.

## After-merge grade

Inside a plan run, when the runbook has **After merge** lines, the walk ended with none
paused, and any post-merge run the walk depends on came back green (the watch above):

1. Dispatch one fresh verifier per `planning/references/verifier-contract.md` (the
   **After-merge** row), wait, and save its block verbatim to `verdicts/after-merge.md`.
   Every earlier grade ended before the merge, so this is the only check that post-merge
   plan clauses actually happened.
2. Its `[GOAL]` gaps go into the Done review's Leftovers; it never re-plans or reverts.
3. Replace the Done review's `Post-merge steps:` line (Step 4) with the verdict and its
   path.
4. When the merge landed in this session but the grade does not run (for example a paused
   walk, or a post-merge run the walk depends on came back red, was never found, or ended
   its watch without a result), replace it with `Post-merge steps: not independently
   graded (<reason>)`, so the review never implies a check that did not run.
