# Research directives and Step 3 triage & question rules

Read this reference when running **Step 2 (Research)** or **Step 3 (Triage open questions
& decisions)** of `planning`.

## Step 2 — Research directives {#step-2-research-directives}

Apply these checks during research before drafting the plan:

- **Research the category, not just the named instance.** When the request names one
  instance of something the repo may have several of — one job to make continuous, one
  config to centralize, one surface to consolidate — search for its siblings before
  completing the plan, and carry each hit into Step 3 as a scope decision. A sibling found
  at the approval gate rewrites the plan; the same sibling found here costs one question.
- **When the request corrects a bad state, also find what regenerates it.** A migration or
  cleanup that only fixes the data leaves whatever produced it free to reproduce the same
  defect on the next run — a script, an importer, a cron job, a form handler, or a
  skill/rule that doesn't validate before writing are all candidates. Search for that
  producer before completing the plan, and carry what you find into Step 3 as a scope
  decision.
- **A page/feature joining an existing repeated pattern may have its membership tracked in
  more than one place.** Wiring a new entry into a nav list, a routing table, a tab
  registry, or any other structure that already has several siblings sometimes means
  updating a second, independently-maintained list that mirrors the first without either
  side pointing at the other (e.g. a route table beside a nav list, a hardcoded switch
  beside a registry). Check for a second list before completing the plan and carry hits
  into Step 3 as a scope decision.
- **A same-session restart — or an earlier grill — is not a blank page.** When the user
  interrupts mid-research to broaden or redirect the request and re-invokes planning, or
  when a `grilling` phase (via `/mentor:grill` directly or Step 1's route) already ran
  earlier in this session, check the conversation for research findings already delivered
  on the same subject before starting a fresh round. Research only the ground the
  broadened request or prior grill genuinely did not cover.
- **Verify literal CLI commands, and claims about a live system's current state, before
  drafting them into the plan.** Verify a deploy/release-shaped step's literal command
  with `--help`, `--dry-run`, or the tool's own docs; verify the deploy target's current
  state (backups, version, rollback path) this session and capture its pre-change state as
  the rollback anchor. Treat a premise about the user's own environment — which clients or
  hosts they use, and whether the input the design reads is produced there — as a
  live-system claim: observe it in that environment before approval (e.g. counting which
  clients produced recent sessions). A process tree shows how a process started, not which
  features run in it; check input production directly. State any live-system claim not
  verified this session — including deploy-target state and user-environment premises — as
  unverified, name its mandatory verification check, and make dependent steps conditional
  on that check.
- **A fast-moving vendor/product/SDK topic goes to the reference skill before memory.**
  When a research topic names an external platform, SDK, or cloud service covered by a
  skill already available in this session's skill list (not a filesystem hunt), load that
  skill before answering, and instruct any research delegate to load it too. Whenever a
  name could mean more than one product or API from the same vendor, state explicitly in
  the findings which one they describe.

## Step 3 — Decision-maker and question rules {#step-3-decision-maker-and-question-rules}

### Decision-maker contract

Apply to whichever agent resolves a constitution-covered decision:

- **Brief** (self-contained; the agent inherits none of your context): open with the
  plan-level `Goal:` line verbatim (per `planning/SKILL.md` → Role resolution), then each
  question in plain words with the options known so far and their consequences, the
  constitution's Decision authority section verbatim, and the evidence with `file:line` or
  command output.
- **Return**, per item: `choice · why · evidence · product_call: yes|no`, plus one
  `needs: <role> · <question>` line for anything another role must settle first. A `yes`
  sends that item to bucket 4 (Product call).
- **One round at a time, batched.** Send every ready item as one brief per role, and all
  roles' briefs in one message so they run in parallel. A `needs:` line goes into that
  role's brief in the next round; never message a running decision agent with it.
- **Never wait idle on a round.** Continue triage, research, and drafting that do not
  depend on the round, and collect its results when they arrive.
- **Effort, model, and provider:** follow Role resolution (explicit session mapping first,
  else host role config; never pick them inside a brief).
- **Logging:** every decision becomes one decision-log row in Step 4 (`result: decided`).
  (Why: [rationale.md](rationale.md) → "Step 3 — why decision agents go out in rounds".)

### Mid-loop scope change

A scope-change request (not a decision *answer* — a change to what the plan covers) pauses
the per-item loop: confirm the scope delta itself — what is kept, what is cut — in one
structured question before continuing. A derived boundary question asked in its place
resolves nothing, because the boundary it assumes was never agreed.

### Question batching and dependency ordering

Resolve queued product calls via the host's structured question UI (`AskUserQuestion` when
available), ordered by dependency: resolve the decision other decisions hang off first,
and let each answer narrow the next question.

- **A decision gets its own call when it is consequential** — it changes what gets built,
  what it costs, or what has to be redone if wrong (e.g. sharply diverging options: an
  afternoon vs a week, or one forecloses what another keeps open).
- **A decision must stay sequential when an earlier answer could change it** — its
  options, its framing, or whether it needs asking at all.
- **Everything else may ride together**, up to the tool's cap of four questions per call.
  Each still gets its own screen and decision brief. Group only decisions that genuinely
  cannot affect each other; when in doubt, ask sequentially.
- **Never offer bulk acceptance as an option on a question**: these decisions share no
  common binary (accept/reject) to apply in bulk.

### Free-typed bulk-accept

If the user free-types an instruction to take your recommendations rather than answering
item by item (e.g. "go with your recommendation", "pick the defaults"), map it onto the
queue: accept the recommended option for every decision still unanswered (every question
carries one by construction). Before completing the plan, name what you are accepting on —
each decision by its plain-language name, one line each — so the user can correct the span
if they meant the whole set vs the remainder. An instruction that also changes scope is a
scope change first: resolve the scope delta above, then resume.

### Standalone questions & decision briefs

**Every question ships with decision support and stands on its own** — the user answers
from the question screen alone, never sent to a file, a plan section, a coined id/code
(`G14`, `P2`), or an earlier turn to learn what the question means. A word the user could
read as themselves — "user" above all — never names a domain entity; rename it (caller,
row, consumer) before the question reaches the screen. Name things in plain language,
quote the deciding evidence rather than only citing where it lives, and state in each
option what it changes and what it costs:

- **Decision brief before the tool call:** give a compact brief in the message text right
  before the call — what the decision is, why it matters to this plan, and the relevant
  evidence (observed behavior, constraints, and quoted deciding lines with `file:line`
  beside the quote). When the decision turns on what is in a data or config artifact, read
  the artifact itself — a summary or the plan's description is not the evidence. Enumerate
  the rows a rule applies to, not just the rule.
- **Options (2–4 per question):** for open-ended decisions (naming, free-form scope),
  synthesize 2–4 concrete candidates from research — the UI adds free-text "Other"
  automatically. Only when you truly cannot form two sensible candidates, ask in plain
  prose.
- **Recommended option first:** put the recommended option first with `(Recommended)`
  appended to its label (for decision questions; fixed workflow gates like Step 6 order by
  position alone). Each option's `description` must carry its concrete consequence or
  trade-off — not a restatement of the label. Recommend the most practical and clean
  solution — never trade maintainability or reliability for implementation speed.
- **`preview` field constraints:** when options are competing shapes (schemas, layouts,
  flows, wording), use `preview` only for a short literal fragment (roughly ≤10 lines),
  never a framed mockup. Box-drawing glyphs and non-ASCII text (Thai, CJK, …) expand to
  6-byte `\uXXXX` JSON escapes and can truncate and fail validation. **If the comparison
  needs a frame, a grid, or aligned columns to be legible, it is not a `preview`**: say so
  in the decision brief and offer a review page (Step 5 / `mentor:previewing`) instead.

### Recording answers, deferrals, and rejections

- Each answer becomes a plan input and a decision-log row (`result: kept`).
- An "Other" answer may open new questions — triage those through the same 4 buckets.
- If the user explicitly defers a decision, record the deferral in the plan (as a flagged
  assumption or under `## Out of scope`) rather than silently choosing for them.
- A rejected or interrupted question is neither an answer nor a deferral — when the
  clarification lands, re-issue the question; a recommendation given in prose never
  resolves a decision.
- An earlier `grilling` phase handles *pre-research* ambiguity and does not skip Step 3
  (research may surface new forks), but a decision already resolved anywhere in the
  conversation is never re-asked.
