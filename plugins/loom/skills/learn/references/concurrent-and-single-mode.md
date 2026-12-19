# `loom:learn` — Concurrent (`--headless --concurrent`) and single-session modes

Read this reference when `concurrent_mode=1` (both `--headless` and `--concurrent` were
passed) **or** when `$2` (a session id or transcript path) was supplied for single-session
mode.

## Concurrent mode (`--headless --concurrent`) {#concurrent-mode}

The daily runner (`loom:automate`) may fire multiple `learn <plugin> --headless
--concurrent` workers against the same plugin's backlog simultaneously, each in its own
isolated git worktree. Passed without `--headless`, `--concurrent` is silently inert.

Because a plain "read candidates, take the oldest" pick has a TOCTOU race across slots,
`concurrent_mode=1` changes exactly four points (every other step is unchanged; the
working-tree guard and unselected-survivor bookkeeping still run as normal):

### 1. Step 4 — Atomic claim (§K.8)

- Acquire the per-plugin claim lock (`$cfg/loom/learning/<plugin>.json.lock`, `mkdir`-based,
  stale and stealable past `2 × maxRunSecs`) and hold it across the **entire** read → pick
  → write span (locking only the write leaves the read race open).
- Compute candidates as usual (index-first §K.2/§K.3), minus any session already present
  in the ledger's live `claims[]` (GC stale crashed-worker claims in the same write).
- **Candidates empty:** release the lock, write `.loom-learn-result.json` with
  `{"outcome": "no-candidate"}` in the invoking cwd (this worker's worktree), skip Steps 5
  and 6, and go straight to Step 7's concurrent summary (still counts as one fire toward
  the daily cap).
- **Candidates non-empty:** pick the oldest, append
  `{sessionId, sessionEndTs, slot, pid, claimedAt}` to `claims[]` in the same write,
  release the lock, and continue into Step 5. Do **not** release the claim here — it stays
  active through analyze → implement → commit so the orchestrator can match the slot at
  merge-back time (and reclaim crashed slots via staleness GC).

### 2. Step 5 item 4 — Commit trailer

Include a `Loom-Session: <full sessionId>` git trailer so the orchestrator can detect
already-merged commits after a crash between cherry-pick and ledger write (§K.8):

```bash
git add "plugins/<plugin>/" && git commit -m "learn(<plugin>): session <sid-8> — <what shipped>" \
  --trailer "Loom-Session=<full sessionId>"
```

### 3. Step 5 item 5 — Result sidecar instead of ledger write

**Skip the direct ledger write (`analyzed[]` and watermark) entirely** — this worker's
commit has not merged onto main yet, and an entry written prematurely would need rollback.
Keep the local `reports/<plugin>-<ts>.md` append, and write the exact `analyzed[]` entry
fields to `.loom-learn-result.json` in the invoking cwd (§K.8):

```json
{ "outcome": "analyzed", "sessionId": "…", "transcriptPath": "…", "project": "…",
  "sessionEndTs": "…", "lineCount": 0, "markerHits": 0, "viaSubagent": false,
  "analyzedAt": "…", "findings": 0 }
```

(`outcome` uses the same enum: `analyzed` | `no-usage` | `error` on malformed return.)
The commit-before-sidecar ordering still holds so a crash between commit and sidecar leaves
the session safely re-eligible. The worker's loop ends after writing the sidecar.

### 4. Steps 6 & 7 — Never publish and never write `lastRun`

- **Step 6 (no-op):** never publish from inside a concurrent worker — it runs in a private
  worktree without visibility into sibling slots. The orchestrator (`daily-run.sh`) checks
  `remaining == 0` and runs `publish-plugin` once per round after folding in every merged
  slot's sidecar.
- **Step 7 (no ledger write):** never write `lastRun` to `$cfg/loom/learning/<plugin>.json`
  outside the claim lock (doing so unlocked reopens the race). Print the worker's summary
  for its slot log and state plainly that `lastRun`/`remaining`/publish bookkeeping for the
  round is the orchestrator's job.

## Step 5-single — Single-session mode (`$2` given) {#step-5-single}

When a session id or transcript path is supplied:

1. Run **Step 1** (validate plugin + resolve chassis), then **skip Steps 2–4** (no ledger
   load, no discovery, no cap, no `--concurrent`).
2. Resolve **that one transcript** via chassis **§A** (plus its subagents dir).
3. Dispatch **one** `Explore` agent (sonnet) with the exact per-agent brief in Step 5 item
   1 (both lenses read from `references/analysis-lenses.md` at the three heading anchors,
   `PROPOSALS ONLY`, same return contract).
4. Order + trim its findings (Step 5 item 2), write `reports/<plugin>-<ts>.md` (evidence
   only — do **not** touch `lastRun` or the ledger), run expert review per **§H**, then
   run **§I confirm** (always interactive — single mode is the manual escape hatch), and
   implement selected items per §D/§E/§F/§G.
5. Run **Step 6** (one publish if anything shipped) and **Step 7**: print the summary and
   state explicitly that this was a single-session run and the ledger, usage index, and
   watermark were left untouched (a later batch `learn <plugin>` will still consider this
   session).
