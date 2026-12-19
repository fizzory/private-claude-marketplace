---
name: learn
description: Learn from EVERY unanalyzed session that used one plugin, across every project of the active config dir — or from ONE named session — improving the plugin with both audit + enhance lenses. With just PLUGIN, discovers matching sessions across all project folders of `$cfg/projects`, filters already-analyzed ones via a per-plugin ledger + watermark, then processes each ONE AT A TIME, oldest first — analyze, expert-review, AUTO-implement approved improvements, COMMIT per session — publishing one release when the backlog drains (--review confirms each session, --dry-run previews; --headless processes exactly ONE session per invocation and never prompts, for the daily runner's loop); with PLUGIN SESSION_ID, analyzes just that session interactively (no discovery, ledger/watermark untouched). Invoke for "learn PLUGIN", "learn from all sessions that used PLUGIN", "audit and enhance PLUGIN from session SESSION_ID", or "/learn PLUGIN". For a quick misbehavior-only pass on one session, use audit-plugin.
metadata:
  version: "1.1.1"
---

# learn — audit + enhance one plugin from its sessions

Three related skills, one job each:

- **`audit-plugin`** — ONE session → one plugin, **AUDIT lens only** (a quick misbehavior-only fix pass).
- **`learn`** (this skill) — a plugin's sessions → one plugin, **both audit + enhance lenses**. Name only
  the plugin and it sweeps **every unanalyzed session** across all project folders, processing each in
  sequence — analyze, review, **implement automatically** — and never re-analyzing one it has seen;
  name a plugin **and a session id** and it analyzes just that **one** session interactively (skipping
  discovery and the ledger/watermark).
- **`track`** — the opt-in indexer that makes `learn`'s discovery instant (works fully without it —
  just slower).

`learn` reuses the two analysis lenses **by reference** (never re-inlined): each per-session agent reads
them straight from **`references/analysis-lenses.md`** at heading anchors — the same file `audit-plugin`
reads, so the AUDIT and ENHANCE briefs have one wording. The multi-session mechanics — marker pattern,
config-dir-wide scan, ledger + watermark, usage index — live in chassis **§K**.

Read the shared chassis first (resolve by glob, then reference §A … §K):

```bash
common="$(find .claude/skills plugins -path '*/references/session-plugin-common.md' 2>/dev/null | head -1)"
echo "${common:-NO_COMMON}"
```

## When NOT to invoke

- **A quick misbehavior-only pass on one session** (the AUDIT lens alone, no enhance) → `audit-plugin`
  (`/audit-plugin <session-id> [plugin]`). Reach for `learn <plugin> <session-id>` instead when you want
  **both** lenses on that one session.
- **Run from outside this marketplace repo.** Discovery is marketplace-agnostic, but the implement +
  publish tail writes `plugins/<plugin>/` and publishes **this** repo — run `learn` with cwd = this
  repo. A plugin tracked from another marketplace is named explicitly (Step 1) with where to run it.
- **The plugin isn't in this repo's `marketplace.json`.** Step 1 refuses it.

## Inputs

- **`$1` — plugin name** (required, e.g. `mentor`). Unqualified — the marketplace is this repo.
- **`$2` — session id / transcript path** (optional). Present → **single-session mode**: analyze only
  that one session (both lenses), **skipping discovery and leaving the ledger/watermark untouched**.
  Absent → **batch mode**: sweep every unanalyzed session (the default flow).
- **`--dry-run`** — batch mode only, Steps 1–4: discover + present candidates, **no agents, no writes**
  (no ledger, no reports). For previewing what a real run would analyze. (In single-session mode there is
  no discovery to preview, so `--dry-run` doesn't apply.)
- **`--review`** — batch mode only: pause each session for a **§I confirm** before implementing its
  approved items. Without it, batch mode implements review-approved items **automatically**.
- **`--headless`** — batch mode, for scheduled/unattended runs (see `loom:automate`): never call
  `AskUserQuestion` — dead ends stop cleanly with a message. Overrides `--review`. Headless processes
  **exactly ONE session per invocation** (the oldest eligible survivor) and reports how many remain,
  so the daily runner can fire once per session with a fresh wall-clock watchdog each time — a kill
  can then only ever cost the one in-flight session, never a finished batch.
- **`--concurrent`** — batch mode, **only meaningful paired with `--headless`** (inert
  alone). Used by `loom:automate` multi-slot rounds: swaps Step 4's pick for an atomic
  §K.8 claim under `$cfg/loom/learning/<plugin>.json.lock`, adds `Loom-Session:` commit
  trailers, writes `.loom-learn-result.json` instead of touching the ledger, and leaves
  Steps 6–7 publish/`lastRun` to the orchestrator — see
  [`references/concurrent-and-single-mode.md`](references/concurrent-and-single-mode.md#concurrent-mode).

`cfg="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"` throughout — **not** §A's `$HOME/.claude` (see §K).

## Mode fork (strip flags FIRST, then read `$2`)

**Parse the flags before anything reads `$2`** — an unstripped `--headless` after the plugin name
would be mistaken for a session id and misroute into single-session mode:

```bash
args="$ARGUMENTS"
dry=0; review=0; headless=0; concurrent=0
case " $args " in *" --dry-run "*)    dry=1;;        esac
case " $args " in *" --review "*)     review=1;;     esac
case " $args " in *" --headless "*)   headless=1;;   esac
case " $args " in *" --concurrent "*) concurrent=1;; esac
args="$(printf '%s' "$args" | sed 's/--dry-run//; s/--review//; s/--headless//; s/--concurrent//' \
       | sed 's/^[[:space:]]*//; s/[[:space:]]*$//; s/[[:space:]][[:space:]]*/ /g')"
set -- $args   # $1 = plugin, $2 = optional session id/path
echo "plugin=$1 session=${2:-} dry=$dry review=$review headless=$headless concurrent=$concurrent"
if [ "$headless" = 1 ]; then review=0; fi   # headless can never pause
concurrent_mode=0
[ "$headless" = 1 ] && [ "$concurrent" = 1 ] && concurrent_mode=1   # --concurrent alone is inert
```

- **`$2` present → single-session mode:** run **Step 1**, jump to **Step 5-single**
  ([`references/concurrent-and-single-mode.md`](references/concurrent-and-single-mode.md#step-5-single)),
  then **Steps 6–7**. Skips Steps 2–4; always interactive (§I confirm); leaves ledger and
  watermark untouched; `--concurrent` ignored.
- **`$2` absent → batch mode:** run Steps 1–7 in order (`concurrent_mode=1` uses
  [`references/concurrent-and-single-mode.md`](references/concurrent-and-single-mode.md#concurrent-mode)
  at Steps 4–7).

---

## Step 1 — Validate the plugin + resolve the chassis

```bash
jq -r '.plugins[].name' .claude-plugin/marketplace.json      # valid targets in THIS repo
```

`$1` unknown/missing → list the valid names and stop. If `$1` isn't in this repo's manifest **but** is
a tracked plugin from another marketplace (`$cfg/loom/learning/config.json` → `track[]`), say so
explicitly: "`<plugin>` is tracked via `<other-marketplace>` — run `/loom:learn <plugin>` from that
marketplace's repo" (tracking is marketplace-agnostic; the tail is repo-scoped). Resolve the chassis
(above) and build the §B purpose line for the target plugin.

## Step 2 — Load the ledger + usage index

```bash
mkdir -p "$cfg/loom/learning/reports"
```

Load `$cfg/loom/learning/<plugin>.json` (§K.4) and `$cfg/loom/learning/usage-index.jsonl` (§K.5).
Corrupt or unknown-`schemaVersion` ledger → move aside (`<plugin>.json.bak-<ts>`), warn, start fresh.
Print a one-line prior state: watermark, `analyzed[]` count, last run, and **whether `<plugin>` is
currently tracked** (present in `config.json`). `--dry-run` loads read-only (never creates the ledger).

## Step 3 — Discover candidate sessions (index-first, §K.1–K.3)

**Index fast path (§K.5):** for each `usage-index.jsonl` line (last-wins per sessionId) —
`plugins[<plugin>] > 0` → **candidate, no scan**; key present as `0` → **skip, no scan**; line missing
the `<plugin>` key, or no line at all → hand to the scan.

**Backfill scan (§K.2):** run the config-dir-wide scan **only** over transcripts whose sessionId is
absent-from-index-or-missing-the-target-key. Build the marker pattern with §K.1 (surface root =
`"$PWD/plugins"`, this repo).

Union the index hits and scan hits, then **filter + order per §K.3** (ledger-outcome-first
eligibility; drop the active session with the `$cfg` restatement; drop transcripts with mtime < 5 min;
namespaced-marker candidates ahead of bare/unqualified-only ones).

- **Zero survivors** → first check for a **stranded bundle**: commits touching `plugins/<plugin>/`
  that never reached the remote (`git log --oneline @{u}..HEAD -- "plugins/<plugin>/"` — a prior run
  committed per session but was killed before its publish). Any found → publish them now via Step 6's
  catch-up path (git itself is the tracker; no ledger state needed). Then/otherwise: "`<plugin>` is
  up to date — no unanalyzed sessions used it." Update `lastRun.at` (and `remaining: 0`), stop cleanly.
- **Out-of-scope notice:** other config dirs may hold matching sessions this run will never see —
  in **either** direction (a `~/.claude` run must report `~/.claude-ntb`'s sessions just as an
  `~/.claude-ntb` run reports `~/.claude`'s). Enumerate siblings — `ls -d "$HOME"/.claude*/projects`
  minus `$cfg/projects` itself — grep each once with the same pattern (count only; never analyze,
  ledger, or watermark them), and print "N matching sessions live in `<dir>` — out of scope for this
  run (active config dir only)." Never let a second config dir masquerade as "up to date".

## Step 4 — Present candidates + cap policy

List survivors, one line each:

```
<sid-8> · <project-dir> · <end-date> · markers N[ +subagents]
```

Plus the **grown-sessions notice** when any `analyzed[]` entry's recorded `lineCount` is now smaller
than the live `wc -l` ("N previously-analyzed sessions have grown — remove their ledger entries to
re-learn": `jq 'del(.analyzed[] | select(.sessionId=="<sid>"))'`).

**Cap (interactive batch) = 12 per run.** ≤ 12 survivors → proceed after printing the list. > 12 →
**one** `AskUserQuestion`: **Newest 12** (default) / Newest 24 / All N (cost warning) / Abort — note
that after this answer an auto-mode run is unattended through to its final publish. Remainders are
ledgered `skipped-cap` **immediately** in one §K.7 write (no watermark clause — re-eligible by
outcome, §K.3 rule 1). **`--dry-run` stops here** — nothing written.

**`--headless` takes ONE, not twelve.** Select only the **oldest** eligible survivor; the rest stay
un-ledgered and remain eligible by the watermark rule (processing oldest-first advances the watermark
only to the processed session's `endTs`, so every newer survivor still clears it — no `skipped-cap`
entries needed). Record the count of unselected survivors: it becomes `lastRun.remaining` in Step 7,
which is how the daily runner decides whether to fire again.

**`concurrent_mode=1`:** replace this plain pick with the §K.8 atomic claim procedure in
[`references/concurrent-and-single-mode.md`](references/concurrent-and-single-mode.md#1-step-4--atomic-claim-k8)
(hold `$cfg/loom/learning/<plugin>.json.lock` across read → pick → write; write
`{"outcome":"no-candidate"}` sidecar and jump to Step 7 if empty; keep claim active until
orchestrator merge-back). The working-tree guard and unselected-survivor count below still
apply.

**Guard the working tree before implementing (batch mode).** If `git status --porcelain
"plugins/<plugin>/"` is already dirty at this point, those are either a killed run's partial edits or
the user's work in progress — this run cannot tell which, and a per-session commit would silently
sweep them in. Interactive: ask the user. `--headless`: stop cleanly with "plugins/<plugin>/ has
uncommitted changes — commit or clean them before the next scheduled run", set `lastRun.remaining: 0`
(so the runner doesn't hammer), and process nothing.

**Order the selected survivors oldest→newest by `sessionEndTs`** before processing. Oldest-first makes
the per-session watermark advance monotonic (Step 5, item 5) and lets fixes accrete forward — a later
session's agent analyzes the plugin as already improved by the earlier sessions' fixes.

## Step 5 — Sequential per-session loop: analyze → review → implement → persist

Resolve the shared lens reference once (the same file `audit-plugin` reads):

```bash
lenses="$(find .claude/skills plugins -path '*/references/analysis-lenses.md' 2>/dev/null | head -1)"
echo "${lenses:-NO_LENSES}"
```

Process the ordered survivors **one at a time** — never in parallel batches. Sequential processing
bounds context (one session's findings in memory at a time), keeps the watermark monotonic, and means
each session's agent sees the plugin source **as already improved** by earlier sessions. For **each**
session, in order:

1. **Dispatch** one `Explore` agent (sonnet) — **paths only, never transcript contents** (§C). Give it:

   - the **main transcript PATH** and the **subagents dir PATH** (§A) for that session;
   - the target plugin root `plugins/<plugin>/` and the §B purpose line;
   - the **PATH of `references/analysis-lenses.md`** plus the three heading anchors to read its lens
     briefs from — the literal strings **`Agent A — AUDIT lens`**, **`Agent B — ENHANCE lens`**, and
     **`Common parse brief`**. The agent locates each by text (never by step number) and **fails loud**
     if an anchor is missing — never guesses the brief;
   - this convergence line: **"the plugin source is current — if the transcript shows behavior already
     fixed in the current source, report it as `already-addressed`, not a finding."**

   The agent runs **both** lenses over its one session and returns **PROPOSALS ONLY** (no `Skill()`, no
   `AskUserQuestion`, no implementing — §C). Return contract:

   ```
   SESSION: <id> · <project> · <end-date>
   FINDINGS   — top 5 per lens, ranked, ≤400 words each, tagged `lens: audit|enhance`
   EVIDENCE   — transcript line refs + `file:line` only
   OPEN QUESTIONS
   ```

   or the single token **`NO USAGE FOUND`** (marker was a false positive → skip items 2–4, record
   outcome `no-usage` in item 5's write, continue with the next session).

2. **Order + trim** the session's findings: same file/root issue → merge; subset/superset → keep
   superset; drop `already-addressed` items (note them in the report); run the **composing-entry-point
   self-notice** (would the result still be manual stitching unless one command/skill drove the pieces
   end to end, where none exists today? if yes, add one thin entry point; if no, add nothing); enforce
   MINIMALITY. **Run-manifest convergence:** a finding matching an item already implemented earlier in
   this run routes as a refinement of that change (or a no-op skip), never a duplicate.

3. **Expert review per session** (chassis **§H**, right-sized): default **ONE** `Plan` reviewer for
   this session's set; escalate to the trio only when the set includes a hook/`hooks.json` merge, a
   settings merge, or multiple artifacts. State the target plugin's design philosophy; fold verdicts
   back in (revise REVISEs, drop REJECTs).

4. **Implement, then COMMIT this session's delta.** Auto mode (default): implement every
   **APPROVE**-verdict item into `plugins/<plugin>/` per §D (catalog) / §E (write safety) / §F
   (`${CLAUDE_PLUGIN_ROOT}` hooks) / §G (validate + grep-confirm) — no confirmation; an edit whose
   effective diff is empty is recorded as a **no-op skip**. **`--review` instead:** run the **§I
   confirm** over this session's reviewed items first (compact cards + one multi-select); zero
   selection → ledger the session and continue the loop.

   If anything landed, commit it now — plain conventional commit, **no version bump, no push**
   (both are the publish's job, Step 6):

   ```bash
   git add "plugins/<plugin>/" && git commit -m "learn(<plugin>): session <sid-8> — <what shipped>"
   ```

   In `concurrent_mode`, add `--trailer "Loom-Session=<full sessionId>"` per
   [`references/concurrent-and-single-mode.md`](references/concurrent-and-single-mode.md#2-step-5-item-4--commit-trailer).

   The commit must come **before** item 5's ledger write (or sidecar write): a kill between
   them leaves the session re-eligible to converge as `already-addressed`, whereas reversing
   them strands work. A failed commit/publish ledgers `error` and continues.

5. **Persist.** Append this session's section to `reports/<plugin>-<ts>.md` (findings,
   verdicts, what was implemented/skipped, evidence, and the commit SHA from item 4). Then
   write `analyzed[]` **and** advance the watermark in **ONE** §K.7 write (`sessionId,
   transcriptPath, project, sessionEndTs, lineCount, markerHits, viaSubagent, analyzedAt,
   findings, outcome`: `analyzed` | `no-usage` | `error`), and drop raw returns from
   context (keep one-line run-manifest entries).

   **In `concurrent_mode`:** keep the local report append, **skip the direct ledger write
   entirely**, and write the same fields to `.loom-learn-result.json` in cwd per
   [`references/concurrent-and-single-mode.md`](references/concurrent-and-single-mode.md#3-step-5-item-5--result-sidecar-instead-of-ledger-write).

**`--headless` exits the loop here** (one session done → Step 6; in `concurrent_mode` Step
6 is a no-op). **Failure isolation:** an agent or implement failure ledgers `error` and
continues.

### Step 5-single — single-session mode (`$2` given)

Follow [`references/concurrent-and-single-mode.md`](references/concurrent-and-single-mode.md#step-5-single)
(resolve one transcript via §A, run one both-lens agent with Step 5 item 1's brief, write
report, §H review + mandatory §I confirm, implement, publish once in Step 6, leave ledger,
usage index, and watermark untouched).

## Step 6 — Publish when the backlog drains

Per-session commits (Step 5 item 4) are the durability layer; publish (§J — hygiene gate
when present, bump, manifest/README sync, push) fires **at most once per invocation**:

- **Interactive batch:** if ≥1 session committed, publish via **§J** once after the loop
  (one bump covers every commit this run made).
- **`--headless`:** publish **only when `remaining` is 0** (last eligible survivor or Step
  3 stranded-bundle catch-up). Otherwise defer (`"N sessions remain — publish deferred"`).
- **Single-session mode:** one implement, one publish if anything shipped.
- **`concurrent_mode`:** skip Step 6 — orchestrator publishes once per round after merging
  and folding sidecars
  ([details](references/concurrent-and-single-mode.md#4-steps-6--7--never-publish-and-never-write-lastrun)).

Target plugin = analyzed plugin (`loom` for `/learn loom`). Pass `--headless` context to
`publish-plugin` so it picks the lower bump class on ambiguity without pausing. Report new
version + `old..new` push and advise `/reload-plugins` (or say nothing to publish).

## Step 7 — Finalize

- **Batch mode:** update `lastRun` (`at`, `sessionsAnalyzed`, `sessionsSkippedCap`,
  `findingsProposed`, `findingsImplemented`, `updatesSkippedNoop`, `publishedVersion`,
  `report`, and **`remaining`** — written on **every** batch exit path, including dead-end
  stops). Print summary: sessions analyzed, findings, commit SHAs, publish/defer status,
  watermark note, plus `/loom:track <plugin>` tip if untracked.
- **`concurrent_mode`:** skip this ledger write (never write unlocked outside the claim
  lock); print slot summary noting orchestrator owns `lastRun`/`remaining`/publish
  ([details](references/concurrent-and-single-mode.md#4-steps-6--7--never-publish-and-never-write-lastrun)).
- **Single-session mode:** print summary stating ledger/watermark were left untouched.

---

## Dispatch / cap policy & rules

- **Ordering & caps:** process selected survivors **oldest→newest, one at a time**
  (namespaced-marker hits ahead of bare-only matches). Interactive cap = **12/run** (>12
  prompts once; remainders ledgered `skipped-cap`). `--headless` takes **ONE** session per
  invocation (oldest eligible; remainder count saved to `lastRun.remaining`).
  `--concurrent` (with `--headless`) takes ONE via §K.8 atomic claim, writes a sidecar
  instead of touching the ledger, and never publishes
  ([details](references/concurrent-and-single-mode.md)).
- **One agent per session, both lenses, paths only (§C):** subagents return **PROPOSALS
  ONLY** (no `Skill()`, `AskUserQuestion`, implementing, or publishing) and read lens
  briefs from `references/analysis-lenses.md` at heading anchors (fail loud if missing).
- **Review before implement (§H):** one `Plan` reviewer by default (trio on hooks /
  settings / multi-artifact); auto mode implements APPROVE items only; `--review` adds §I
  confirm.
- **Commit before ledger write, publish at drain:** commit each session's delta (no bump,
  no push) before writing `analyzed[]` + watermark in one §K.7 write (or `.loom-learn-result.json`
  sidecar in `concurrent_mode`). Publish at most once per invocation when the queue drains
  (or on stranded-bundle catch-up); git tracks pending commits, never a ledger field.
- **State in config dir only:** `$cfg/loom/learning/`; always `$cfg`, never hardcoded
  `$HOME/.claude`.

## Done when

- Plugin validated against `marketplace.json`; chassis, ledger, and usage index loaded;
  candidates discovered index-first with §K.2 backfill and filtered per §K.3 (active and
  <5-min transcripts excluded); out-of-scope config-dir notice printed when siblings exist.
- **Zero survivors** (after stranded-bundle check) → `"up to date"`, `lastRun`-only
  update, clean stop; **`--dry-run`** → candidates + cap previewed, nothing written;
  **batch run** → selected survivors processed oldest→newest, one at a time (one both-lens
  sonnet agent, paths only, findings trimmed/converged, §H review, auto APPROVE or `--review`
  §I confirm, **committed before** one §K.7 ledger+watermark write, errors isolated),
  published (§J) iff queue drained with commits pending, and summary printed with commit
  SHAs + `lastRun.remaining` (+ track tip if untracked).
- **Single-session mode:** interactive (§H + §I), published once if shipped, ledger and
  watermark untouched.
- **`--headless`:** zero `AskUserQuestion` calls, ≤1 session processed, `lastRun.remaining`
  written on every exit path, clean stop on dirty `plugins/<plugin>/`.
- **`--headless --concurrent`:** §K.8 atomic claim, `Loom-Session:` commit trailer,
  `.loom-learn-result.json` sidecar instead of ledger write, no worker publish or `lastRun`
  write.
