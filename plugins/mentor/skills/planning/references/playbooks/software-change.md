Overlay a mentor plan run loads when the requested goal is a change to a repository's
code, tests, config, dependencies or CI, such as a bug fix or feature. It supplies
research, checks, always-pause items, delivery, evidence and run rules; it never
plans or approves independently. Use the retrospective skill for lessons from a
finished session, and shipping or merging directly for a standalone delivery request.

# Playbook — software change

## Host portability

Use a structured question UI when the host offers one; otherwise ask the same focused question directly and wait for the answer. If delegated agents are unavailable or prohibited, perform the required research, review, or implementation serially and retain the same evidence, scope, and verification contract. Treat Mentor helpers as optional host integrations: resolve them with `PLUGIN_ROOT` first, then `CLAUDE_PLUGIN_ROOT`; if neither is available, work from the repository's durable `.mentor/` artifacts and report any state action that cannot be performed safely. This rule overrides later host-specific tool names, preserving user choice and plan continuity across hosts.

Mentor's main workflow (`planning`) is general-purpose and never names git, tests,
CI, or pull requests. This playbook is where those live. Planning loads it when the
goal is a code change, records `## Playbook: software-change` plus a
decision-log row, and reads the five overlays and the Run rules below at the points
they name. Nothing here replaces a planning rule; each overlay only fills a slot the
general flow leaves open.

## 1. Research directives (planning Step 2)

Before planning completes the plan, find and cite with `file:line`:

- **Callers and dependents** of every function, type, endpoint, or config key the
  change touches — the set a reviewer will ask about first.
- **Existing tests** that cover the area, and the **check commands** the repo itself
  uses: test, typecheck, lint, build (`package.json` scripts, `Makefile`, CI config,
  `CONTRIBUTING`). Run each once now and record the result as an experiment row —
  a pre-existing failure found here is a scope decision, not a surprise at the end.
- **The base branch** and whether it is protected, from the remote's settings or the
  repo's docs.
- **How each persona signs in**, for every persona a permission or access scenario
  names: an interactive session, a service or application token, and so on, and
  confirm that the endpoint in question accepts that channel. A machine-only or
  service identity never stands in for a person, because grants and tests planned
  for a persona that cannot reach the endpoint are wasted work and a rollback hazard.
  (Why: `../rationale.md` → **Software-change research — why each persona's sign-in
  channel is cited**.)

## 2. Definition of done (Goal check and `Done when:`)

- **Goal check**: the repo's own check command(s) pass on the final tree, plus one
  behavioural check per use case scenario (a test that fails before and passes after,
  or a command whose output shows the new behaviour). Include the before/after
  `git rev-parse HEAD` and `git status --porcelain --untracked-files=all` proof below
  for the final-tree checks and any reused output. Name the exact commands.
- **`Done when:`** per step: the bounded check that proves that step — a targeted test,
  a typecheck, a build. End-to-end proof of a running multi-service stack belongs in a
  `## Verification` topic, not a step.
- **Reuse proof**: apply [the verifier contract](../verifier-contract.md) → **Evidence reuse**.
  Record the full `git rev-parse HEAD` and `git status --porcelain --untracked-files=all`
  before and after each check, and repeat this proof when reusing output. All HEADs
  must match and every status must be empty for reuse; an unchanged HEAD alone hides
  tracked or untracked edits.
- **Scratch-write grades** ([the verifier contract](../verifier-contract.md) → access
  mode): the brief points `TMPDIR` and the toolchain's cache variables (`GOCACHE`/`GOTMPDIR`,
  `NPM_CONFIG_CACHE`, …) at writable ignored or out-of-repo paths, and the verifier records
  `git status --porcelain --untracked-files=all` before and after; the two must match.
- **Command hygiene**: a `git diff`/`git log` against a path puts `--` before the path
  (`git log <range> -- <path>`) — without it, a path that later collides with a revision
  name fails the check.
- A constitution's Definition of done, when present, wins over these defaults.

## 3. Extra always-pause items (the run)

Added to the constitution's list or the built-in default (a union — nothing here
removes an item):

- Force-push, or any push to the base branch or a protected branch
- Merging a pull request into a shared branch
- Database migrations that drop or rewrite data, or cannot be rolled back
- Changing CI secrets, deploy config, or release tags
- A working tree with changes the run cannot attribute to the plan

Everything else — creating a feature branch, committing, pushing that branch, opening
a pull request, re-running a flaky check — is reversible and proceeds without asking.

## 4. Deliver mode (the run's deliver state)

Replaces planning's general deliver state, in this order:

1. `Skill(skill="mentor:shipping")` — its **Standalone vs inside a plan run** section
   governs what it asks and what goes in the PR body.
2. `Skill(skill="mentor:merging")` grades the PR (Step 3.5). Under a merge grant it
   merges; otherwise its merge question is the run's hand-over (Step 4). Then it walks
   the runbook's **After merge** steps (Step 6).

The run is `done` when the PR is open and graded (or merged, under a merge grant). When a
merge lands in this session (under a merge grant, or on the user's Merge now at the
hand-over), merging Step 6's After-merge walk and grade follow, and their result is
reported on one line under the verdict line: `after-merge: PASS | FAIL | not graded ·
<n> leftovers added`.

**Review checklist.** Merging Step 3.5 gives this block to the pull request's verifier, so a
serious problem the Goal check never named is found before the merge. When it applies and
which findings block: [the verifier contract](../verifier-contract.md) → **Who is
dispatched** and **How the verdict is decided**. (Source, licence and the one bullet left
out: `../rationale.md` → **Software-change build rules and review checklist — why they are
ponytail's words**.)

```text
## 1. Understand first

- Read the diff, then the code it touches: callers of every changed function,
  the functions it calls, the tests, the README.
- Trace the real flow: where data comes in, what is stored, what goes out.
- A change can break code it does not touch. When a signature, return value
  or behavior changes, grep every caller.
- Find the expected load in the repo (README, deploy config): one person
  running a script, or many users and processes at once. Judge scale against
  that, and say which load you assumed.

## 2. Look for

1. **Bug:** wrong result, crash, missed edge case (empty, zero, last item,
   rounding, time zones), a caller broken by the change, a fix applied in one
   caller while the shared function stays broken. At every limit, try the
   values just below and just above it, and check each result against the
   rule the code itself follows, not only against the ticket's examples.
2. **Risk:** security holes (injection, weak randomness, secrets, missing
   checks on input from users), data loss (errors swallowed, writes in the
   wrong order, no transaction).
3. **Scale:** fine for one user, wrong for many: check-then-write races, the
   same work done by every process, memory or lists that only grow, a query
   per item, O(n^2) on big input, per-process state that must be shared.
4. **Missing test:** risky new logic (a branch, a parser, money, security,
   data writes, a bug fix) with no test that fails when it breaks. One good
   test, not coverage.
5. **Speed:** big slowdowns are problems. Small wins (work repeated in a hot
   loop) are suggestions; some software counts every millisecond.
6. **Lean:** code that should not exist or should be smaller.
   - delete: dead code, unused options, speculative features
   - reuse: the repo already has this helper (name the path)
   - stdlib / native: the standard library or platform already does it; a
     new dependency for a few lines
   - yagni: abstraction with one implementation, config nobody sets
   - merge: near-copies that must change together
   - split: one function doing several unrelated jobs, so it is hard to read
     or test. Split by job, never by line count, and never into helpers that
     exist only to make a function shorter.

## 3. Check before you report

- Every finding needs a concrete case: "this input or situation leads to this
  wrong result". No case, no finding.
- Re-read the lines and confirm: the caller exists, the value can really be
  empty, the code really is unused.
- A shortcut marked with a `shortcut:` (or older `ponytail:`) comment that names its limit is a
  decision, not a finding, unless the expected load already crosses it.
- Propose the smallest fix that works. Prefer fixes that delete code. Never
  add layers, frameworks or config the problem does not need.
- No style taste, no "consider", no vague worries.
```

## 5. Evidence kinds (the Done review)

Record a per-check evidence bundle in every verdict: §2's before/after HEAD and
status proof; command, cwd, exit code and output; tool, dependency and config inputs;
verifier identity; and the source verdict path and check citation (`none` for fresh
output). Preserve the source bundle when reusing, label its output reused, and add
the current verifier's identity and proof that command and cwd match the source
verdict and inputs are unchanged. This lets the next stage check provenance without
trusting a prior PASS.

Per use case scenario, prefer in this order:

- the test or command output that shows the behaviour, as a short inline excerpt;
- the CI run link for the PR's checks — added to the PR body at delivery, since the Done
  review is written before the PR exists;
- `git diff --stat` for the scope of the change;
- a screenshot under `.mentor/plans/<slug>/evidence/` for a visible UI change, cited as
  `local: …` (the folder is gitignored);
- `evidence: not capturable on this host, verify by <command>` when none of these is
  possible.

The **runbook** part of the Done review is required when the change ships a migration,
a feature-flag flip, a config or secret change, or a deploy: numbered **Before merge**,
**Merge**, **After merge**, and **Rollback** steps. Otherwise it reads
`Runbook: n/a, merge is self-contained`.

## 6. Run rules (After Proceed)

- **Build rules**: solve the whole step with the least new code. Whoever builds a step that
  changes code, the main thread or a delegated builder, follows this block from the first
  edit. A delegated builder's brief carries the block and the two lines under it word for
  word, because that builder never reads this file, and extra code is harder to trim at the
  end than to leave out. (Why, the source and its licence: `../rationale.md` →
  **Software-change build rules and review checklist — why they are ponytail's words**.)

  ```text
  ## Before you write

  Read the task and the code it touches. List every place your change must reach: callers, tests, fixtures, config, exports. Check what your change could break for users: data it would destroy or expose, callers that stop working. That is scope. Extra features are not.

  ## The smallest complete change

  Take the first option that fully works:

  1. Does it need to exist? Skip features, options and flexibility nobody asked for, and name them in one line. A vague request ("build me X") gets the smallest version that does the core job.
  2. Already in this codebase (a helper, component, service, pattern)? Use it the way the surrounding code does.
  3. Standard library or a platform feature? Use it, unless the project has its own. A house component beats a native widget.
  4. An installed dependency? Use it. Never add a dependency for a few lines.
  5. Can it be one line a reader gets at a glance? One line.
  6. Otherwise: the minimum code that works.

  - Be lazy about the solution, never about the change itself: finish every part the task needs, including the callers, tests and fixtures your change breaks.
  - No abstraction, wrapper, type conversion, option, config, boilerplate or "for later" code nobody asked for. Keep values in the form the platform already gives you. Deletion beats addition. Keep the structure the codebase already has: its layers, interfaces and conventions.
  - The shortest working diff wins, once you know everything it must touch. A one-liner that needs decoding is not short.
  - Comment only the why the code cannot show, in one line.
  - Bug fix: before you edit, grep every caller of the function you touch, then fix the root cause once in the shared code.
  - Code you move or merge keeps its error handling and validation.
  - Between options of equal size, take the one that is correct on edge cases.
  - Lazy code without its check is unfinished: new non-trivial logic (a branch, a loop, a parser, money or security, or a whole new script or app) leaves one small test or an assert-based self-check. Trivial changes need none.
  - A shortcut with a known limit gets a code comment in this form: `shortcut: <the limit>, <when to upgrade>`.

  Never cut: validation at trust boundaries, error handling that prevents data loss, security, accessibility, the calibration real hardware needs, anything the user asked for.
  ```

  - The block decides how a step is built, never whether an approved step is built: build a
    step you think is unnecessary anyway, and name it as a leftover.
  - End the hand-back with what you skipped or did not check, any risk, and every
    `shortcut:` comment the change adds.

  Whoever built the step, the run logs what that ending names as one decision-log row and
  lists it in the Done review's leftovers.
- **Cleanup before the last grade**: once per run, when the last implementation step
  looks done and before its first grade is dispatched, run `/simplify` in the main
  thread, never inside a delegated brief, so that step's verifier grades the cleaned-up
  tree. Skip it when hillclimb is also selected. If `/simplify` is unavailable, do
  shipping Step 3's solo review of the working-tree diff instead and note that in the
  pass's row. Note `git status --porcelain --untracked-files=all` before the pass.
  After it, restore or delete each path the pass changed or created that the
  plan's steps don't account for and that was clean before the pass; if such a path was
  already dirty, or a path the plan keeps imports or references it, leave it and log a
  `review?: needed` row. Log the pass itself as one decision-log row.
- **Design new UI through `interface-design`**: when a step builds a UI surface that does
  not exist yet (a new screen, or a new dialog, form, panel or state on an existing one),
  its builder runs `Skill(skill="mentor:interface-design")` in design mode for that
  surface. A delegated builder's brief says it runs inside an approved mentor run and
  names the stack and the surfaces, plus any UI the approved plan already fixes (a
  previewed mockup, a use case's screen). That UI wins on what it fixes and design mode
  decides only what it leaves open, except that an `interface-design` accessibility guard
  wins over it; each such change is its own `review?: needed` row. Skip it for marketing
  or brand visuals, and where the plan or the constitution sets a different design
  direction; existing UI a step changes is not redesigned, and the audit below covers it
  when it applies. Design mode shapes the UI only: the step still builds the routing, data
  and wiring its plan covers, and a *needs a plan* item outside that is handled like an
  audit finding below. Log each design pass as one decision-log row whose evidence is its
  output (files changed, the design decisions, items left unapplied, its verify rows and
  Evidence); keep that output out of the verifier's brief, because it is the builder's own
  claim, never a grade. A missing `modern-web-guidance` it reports is a `review?: needed`
  row. The audit below still runs when its own condition holds. Designing to one principle
  set while building gives each new surface the same structure, rather than whatever its
  builder chose. (Why: `../rationale.md` → **Software-change run rules — why new UI is
  designed through interface-design**.)
- **Self-explanation audit before a UI step's grade**: when the plan's goal or
  constraints ask for a minimal-copy or self-explanatory UI, or any of `interface-design`'s
  principles, run
  `Skill(skill="mentor:interface-design")` in audit mode on the built UI before
  the first grade of each step that builds or changes that UI, and hand its findings to
  that step's verifier. The grader then judges the work with the audit in view, instead
  of a Verification topic meeting the same finding after every step is ticked. When that
  step is also the last one, run the audit after the cleanup pass above, so the audit and
  the grader see the same tree. Fix a finding in the step only when its `Done when:` or the
  Goal check cannot pass without it; list every other finding as a Done review leftover,
  and log a product call among them as a `review?: needed` row. (Why:
  `previewing/references/rationale.md` → **Why the self-explanation audit runs on the
  mockup**.)
