---
name: automate
description: Set up (or manage) a DAILY scheduled headless run that harvests configured projects and learns tracked plugins automatically — launchd on macOS, cron on Linux, driving "claude -p '/loom:harvest --headless'" per project and concurrent rounds of "/loom:learn PLUGIN --headless --concurrent" per tracked plugin (up to 3 fires at once, each with its own wall-clock watchdog). Each CLAUDE_CONFIG_DIR gets its own fully isolated schedule (per-config launchd label / cron marker; the runner pins sessions + credentials to its own install's config dir) — setting up from one config dir never touches another's. Use when the user says "automate loom", "schedule daily harvest/learn", "run harvest every day", "set up the loom daily job", "/loom:automate", or asks how to make harvesting/learning happen without them. Also handles "--status" (show schedule + last run) and "--stop" (uninstall the schedule, keep config). Setup is idempotent — re-run anytime to change projects or the schedule time.
metadata:
  version: "0.5.0"
---

# automate — daily headless harvest + learn

Install a once-a-day scheduled job that runs `loom:harvest` over a **configured list of projects** and
`loom:learn` over every **tracked plugin** (from `loom:track`'s registry), fully unattended. Both
skills' `--headless` flags guarantee zero prompts; their ledgers + watermarks make every run
incremental and idempotent. Learn runs as **concurrent rounds**: each round fires up to `concurrency`
(config, 1–3, default 3) `claude -p "/loom:learn <plugin> --headless --concurrent"` invocations at
once — one per isolated git worktree slot — each claiming and processing exactly one session
(committing its delta inside its own worktree), and the runner keeps firing rounds while the plugin's
backlog remains, up to 24 fires/plugin/day summed across every slot. The orchestrator alone owns
everything shared — merging each round's worktree commits back onto the marketplace repo in claim
order, writing the ledger only after a clean merge, and publishing the whole bundle once the backlog
drains — so a kill still bounds at most one in-flight session per slot, never a whole round or a
finished batch. When `notify.email` is configured, every real run ends by firing
`/loom:daily-report --headless` — a claude-written email summary of what the day changed, sent via
the Gmail MCP; its failures are verdict-neutral (they land in a `fail-notify-<date>` marker, never
the day's own), so a broken mailer can't un-stamp a good day.

**Say the tradeoff up front, before installing anything:** the scheduled runs use
`--permission-mode bypassPermissions` — Claude edits files and (for `learn`) commits + pushes the
marketplace repo without asking. The guardrails are real but post-hoc: harvest folds only into
**project scope**, so `git diff` in each project reviews what landed; learn implements only
expert-review-approved items and publishes through `publish-plugin`'s validated flow. If the user is
not comfortable with that, stop here and suggest running `/loom:harvest --review` manually instead.

`cfg="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"` throughout. **Everything this skill installs is scoped to
that one config dir** — schedule label, runner copy, state, and the headless sessions + credentials the
runs use. A machine can hold several installs (e.g. `~/.claude` and `~/.claude-ntb`), one per config
dir, side by side; never inspect, migrate, or remove another config dir's schedule. All state lives
under `$cfg/loom/automation/`:

```
$cfg/loom/automation/
├── config.json          # targets + schedule (schema below)
├── bin/daily-run.sh     # the installed runner (copied from this plugin)
├── logs/
│   ├── daily-<date>.log          # + logs/launchd.log: anything before the runner's own redirect —
│   │                              # shared orchestrator log (harvest, plus round-level learn events)
│   └── daily-<date>-slot-N.log   # one per concurrent learn slot — that slot's own claude output only
├── run.lock/             # transient: held while a run is in flight (self-healing — the runner steals stale locks)
├── worktrees/<plugin>-slot-N/    # one isolated git worktree per concurrent learn slot (N = 1..concurrency);
│                                 # set up once per plugin's daily batch, reset before every round, torn down
│                                 # at the end — carries a `.loom-learn-result.json` sidecar (the worker's
│                                 # analyzed[] entry + outcome) once that slot's claude exits
├── slots/<plugin>-slot-N.{pid,ec}  # per-slot statefiles: POSIX sh has no arrays, so the round loop tracks
│                                   # each backgrounded slot's pid, and — once it exits — its exit code, here
└── stamps/
    ├── last-ok          # once-per-day SUCCESS stamp
    ├── fail-<date>      # per-day failure markers (auto-pruned after 30 days)
    └── fail-notify-<date>  # daily-report EMAIL failures only (same prune) — kept out of
                            # fail-<date> so a broken mailer never fails the day itself
```

The per-plugin claim lock (`$cfg/loom/learning/<plugin>.json.lock`, `mkdir`-based) and the ledger it
guards (`$cfg/loom/learning/<plugin>.json`) live next to `loom:track`'s registry, not under
`automation/` — every concurrent slot's ledger write is serialized through that lock (Edge cases
below).

## Step 1 — Resolve mode (from `$ARGUMENTS`)

- **no argument** → **setup / refresh** (first run and re-runs are the same flow — idempotent),
- **`--status`** → report and stop,
- **`--stop`** → uninstall the schedule and stop.

## Step 2 — Setup / refresh

1. **Gather targets.** Ask (one `AskUserQuestion` batch, skipping anything already in an existing
   `config.json` unless the user wants changes):
   - **Projects to harvest** — absolute directory paths. Offer the current project root as a default
     option; the user can add more via "Other".
   - **Schedule time** — hour of day (default 09:00 local).
   - **Marketplace repo** for the learn phase — default to the cwd's git root when it contains
     `.claude-plugin/marketplace.json`, otherwise ask for the path (learn must run with cwd = its
     marketplace repo). If the user has no marketplace repo, the learn phase is simply skipped —
     that's fine, record `marketplaceRepo` as absent.
   - **Notification email** — optional; the address the end-of-run summary is emailed to
     (`notify.email`). Skipping it just disables the email. Delivery goes through the **Gmail MCP
     connector**, so it only works once the Gmail connector is enabled for this config dir's
     claude.ai account — say so when the user opts in, and point at `/loom:daily-report --dry-run`
     to test composition without sending (and `/loom:daily-report` to test the whole path).

   Learn's plugin list is **not** asked here — the runner reads `$cfg/loom/learning/config.json`
   (`loom:track`'s registry) live at run time, so `/loom:track <plugin>` additions are picked up with
   no re-setup. If nothing is tracked yet, note that the learn phase will no-op and point at
   `/loom:track`. The model / effort / ceiling / concurrency knobs aren't asked here either — Step
   2.2 says why.

2. **Write `config.json`** under §E merge-json discipline (timestamped backup when it exists →
   `jq` → `jq empty` validate → restore on invalid; the chassis-resolution glob from `loom`'s other
   skills finds `session-plugin-common.md` if you need the recipe verbatim):

   ```json
   { "schemaVersion": 1,
     "projects": [ { "root": "/abs/path/to/project", "addedAt": "<iso8601>" } ],
     "schedule": { "hour": 9, "minute": 0 },
     "permissionMode": "bypassPermissions",
     "marketplaceRepo": "/abs/path/to/marketplace-repo",
     "notify": { "email": "you@example.com" } }
   ```

   Omit the `notify` key entirely when the user skipped the email — the runner treats an absent
   key as "no email", no placeholder needed.

   The runner reads `projects`, `permissionMode`, `marketplaceRepo`, `notify.email`, `model`,
   `effort`, `maxRunSecs`, and `concurrency` at every fire; `schedule` is read only by THIS skill
   when building the plist/crontab — editing it in the file does nothing until `/loom:automate` is
   re-run. Learn's plugin list is never stored here (it comes from track's registry, live).

   **Don't ask about `model`, `effort`, `maxRunSecs`, or `concurrency`, and don't write them** —
   they carry defaults that suit an unattended run, and an absent key is what lets a later default
   improvement reach existing installs the next time `/loom:automate` refreshes the runner copy.
   The runner is the source of truth and the table only mirrors it, so when the two disagree read
   `$cfg/loom/automation/bin/daily-run.sh` — the copy that actually fires. (The plugin's
   `scripts/automate/daily-run.sh` is only what the *next* re-install would put there.)

   | key | default | why that default |
   |---|---|---|
   | `model` | `claude-sonnet-5` | Sonnet is materially cheaper than the prior Opus default for a daily unattended job. `maxRunSecs` is deliberately **unchanged** by this switch — cheapening the model is the safe direction (see below), so the ceiling needs no matching cut. |
   | `effort` | `xhigh` | These runs read long transcripts whole and then rewrite plugin sources with nobody watching — a shallow pass produces edits the user unpicks by hand later, which costs more than the run saved. |
   | `maxRunSecs` | `7200` | Per-invocation wall-clock ceiling. Learn does ONE session per invocation per slot (the runner loops rounds), so the ceiling bounds a single session's analyze→implement→commit — a kill costs at most that one in-flight session, never a whole round. |
   | `concurrency` | `3` | Learn slots fired per round — up to this many `/loom:learn <plugin> --headless --concurrent` invocations run at once, one per isolated git worktree, each claiming a different backlog session. Guarded to 1–3. |

   **During setup**, mention them only if asked how to tune cost/speed/thoroughness
   (`--status` always reports them). All four take effect on the next fire without
   re-install (`schedule` requires re-running `/loom:automate`). Use `"model": ""` /
   `"effort": ""` to omit flags on older CLIs; non-positive/octal `maxRunSecs` falls back
   to `7200`, out-of-range `concurrency` falls back to `3`, and `"concurrency": 1` stages
   single-slot runs. Treat model/effort and `maxRunSecs` as coupled — raising effort or
   switching to a slower model requires raising `maxRunSecs` (cheapening the model while
   keeping `7200` is safe).

3. **Install the runner copy.** First the in-flight guard: if `$cfg/loom/automation/run.lock`
   exists and is younger than 2× `maxRunSecs` (4 hours at the default — the same staleness
   threshold the runner itself uses to decide a lock is a crash leftover), a headless
   `bypassPermissions` run is live **right now** — replacing its script or (in the next step)
   unloading its job kills a claude mid-write, possibly mid-commit in the marketplace repo. Say
   so, point at `logs/daily-<today>.log`, and proceed only on an explicit go-ahead or once the
   lock ages out.

   ```bash
   lock="$cfg/loom/automation/run.lock"
   [ -d "$lock" ] && age=$(( $(date +%s) - $(stat -c %Y "$lock" 2>/dev/null || stat -f %m "$lock" 2>/dev/null || date +%s) ))
   # GNU stat first, BSD second — GNU's -f means --file-system and corrupts the arithmetic
   max=$(jq -r '.maxRunSecs // 7200' "$cfg/loom/automation/config.json" 2>/dev/null)
   case "$max" in ''|*[!0-9]*|0*) max=7200 ;; esac   # same guard the runner applies
   # live when age <= 2*max — the runner steals only when age EXCEEDS it, so match that boundary
   # exactly; anything older is a crash leftover the runner would steal on its own
   ```

   Then copy the bundled script to config-dir state and make it executable — the scheduler must
   never point into the plugin cache, which moves on plugin updates:

   ```bash
   mkdir -p "$cfg/loom/automation/bin" "$cfg/loom/automation/logs" "$cfg/loom/automation/stamps"
   src="${CLAUDE_PLUGIN_ROOT:-}"
   [ -f "$src/scripts/automate/daily-run.sh" ] \
     || src="$(find "$cfg/plugins" -path '*loom*/scripts/automate/daily-run.sh' 2>/dev/null -exec ls -t {} + \
               | head -1 | sed 's|/scripts/automate/daily-run.sh$||')"   # cache + marketplace-clone layouts; ls -t picks the NEWEST when several cached versions coexist
   [ -f "$src/scripts/automate/daily-run.sh" ] \
     || { echo "ABORT: cannot locate the bundled daily-run.sh — is the loom plugin installed?"; exit 1; }
   cp "$src/scripts/automate/daily-run.sh" "$cfg/loom/automation/bin/daily-run.sh.new"
   chmod +x "$cfg/loom/automation/bin/daily-run.sh.new"
   mv "$cfg/loom/automation/bin/daily-run.sh.new" "$cfg/loom/automation/bin/daily-run.sh"
   ```

   Temp + `mv`, never `cp` onto the live path: a scheduled run may be executing that file at
   this very moment, and `sh` reads scripts incrementally by offset — an in-place overwrite
   shifts every byte under a running interpreter. `mv` swaps the inode, so running shells finish
   on the old copy.

   Re-running setup refreshes this copy, so plugin updates propagate on the next `/loom:automate`.

4. **Install the schedule** (OS from `uname -s`):

   launchd and cron hand the job a **bare environment** — no user PATH, no `CLAUDE_CONFIG_DIR`.
   The installer must bake PATH in, or the runner finds neither `jq` nor `claude` while still
   looking "installed". Bake `CLAUDE_CONFIG_DIR` in too, even though the current runner derives
   the config dir from its own installed location and exports it itself (pinning sessions and
   credentials to this install no matter how it's fired): for that runner the baked value is a
   harmless no-op, but it is the only guard keeping a STALE runner copy — one installed before
   self-location existed, or refreshed from an older plugin cache — from silently falling back
   to `~/.claude` and running another install's projects with its credentials. Resolve now:

   ```bash
   command -v claude >/dev/null || { echo "ABORT: claude not on PATH — cannot bake a valid PATH into the schedule"; exit 1; }
   claude --help 2>&1 | grep -q -- '--effort' \
     || echo "WARN: this claude predates --effort; the runner passes it every fire and an unknown flag is a hard parse error — set \"effort\": \"\" (and \"model\": \"\" if the model id is also rejected) in config.json, or upgrade the CLI"
   claude_dir="$(dirname "$(command -v claude)")"   # e.g. /Users/you/.local/bin — never '.' (the exit above guarantees it)
   runner="$cfg/loom/automation/bin/daily-run.sh"   # substitute the REAL absolute path below
   HOUR=$(jq -r '.schedule.hour // 9' "$cfg/loom/automation/config.json")
   MINUTE=$(jq -r '.schedule.minute // 0' "$cfg/loom/automation/config.json")
   slug="$(basename "$cfg" | sed 's/^\.*//; s/[^A-Za-z0-9-]/-/g')"   # .claude → claude, .claude-ntb → claude-ntb; use the path as configured — a symlinked cfg keeps its logical name, so the label stays stable
   label="com.loom.daily.$slug"
   ```

   An ABORT anywhere in setup stops with nothing installed. (`$HOUR`/`$MINUTE` feed both
   the plist's `StartCalendarInterval` and crontab — left undefined they'd silently
   schedule midnight.) Before writing the schedule,
   run the **label-collision ownership guard** (abort if an existing schedule for `$label`
   / `loom-automate:$slug` points to a different `$cfg`'s runner) and then install + run
   legacy migration for the current OS (`Darwin` `launchd` plist or `Linux` per-slug
   `crontab` block) using the exact templates and scripts in
   [`references/scheduler-install-and-edge-cases.md`](references/scheduler-install-and-edge-cases.md):
   - Always bake both `PATH` (leading with `$claude_dir`) and `CLAUDE_CONFIG_DIR=$cfg`.
   - Migrate a pre-isolation shared schedule (`com.loom.daily.plist` or unsuffixed
     `# >>> loom-automate >>>`) **only** when it points into this `$cfg`; leave another
     install's untouched and mention it (clear retired `com.loom.daily.plist.bak.*` via
     `find`).

5. **Confirm + first-run offer.** Print what was installed (schedule time, projects, tracked plugins
   found, marketplace repo, the notification email — or "email: off" — with a reminder that
   delivery needs the Gmail connector enabled, log/stamp paths, and the model / effort /
   per-invocation ceiling / concurrent-slot count the runs will use — defaults unless
   `config.json` overrides them). Name
   those four even though Step 2.2 says not to *ask* about them: the user is opting into
   unattended runs on a capable model at high effort, running up to `concurrency` sessions at
   once, and setup is where that gets said out loud rather than left for someone to discover in
   `--status`. Then offer to fire the runner once now in the background
   (`nohup sh "$cfg/loom/automation/bin/daily-run.sh" &`) so the user can inspect
   `logs/daily-<today>.log` instead of waiting for tomorrow.

## Step 3 — `--status`

Report, without changing anything: whether `config.json` exists (print projects + schedule +
marketplace repo, and the effective model / effort / `maxRunSecs` / `concurrency` — printing the
defaults when the keys are absent **or invalid**, applying the same positive-integer (or, for
`concurrency`, 1–3) guard the runner does, because "what will tonight's run actually use" is the
question `--status` answers and echoing a literal `"maxRunSecs": "abc"` answers it wrongly),
whether **this config dir's** schedule is live (compute `$slug`/`$label` from
`$cfg` as in setup, then `launchctl list | awk '{print $3}' | grep -qxF "$label"` on macOS;
`crontab -l | grep -F "loom-automate:$slug >>>"` on Linux — the match must be anchored:
`com.loom.daily.claude` is a strict prefix of `com.loom.daily.claude-ntb`, so a bare substring
grep reports a neighbour install's schedule as this one's), the tracked-plugin list the learn
phase would use, the notification email (`notify.email`, or "email: not configured") plus the
newest `stamps/fail-notify-<date>` marker's contents when one exists — an email that has been
silently failing for days is exactly what `--status` exists to surface — the stamp date, and the
tail of the newest log file. Legacy detection, both
OSes: a shared unsuffixed schedule may predate isolation — check
`~/Library/LaunchAgents/com.loom.daily.plist` on macOS, the unsuffixed
`# >>> loom-automate >>>` block on Linux, with the ownership test
(`grep -qF "$cfg/loom/automation/bin/daily-run.sh"`). Pointing into this `$cfg` → report a
pre-isolation schedule the next setup run migrates; pointing elsewhere → another install's, say
so and don't count it as this one's.

**Live-run check.** "Is the schedule installed" (above) is a different question from "is a run
executing right now" — answer both. Reuse Step 2.3's exact run.lock freshness test: a fresh
`$cfg/loom/automation/run.lock` (a `mkdir`-based dir; live iff `age <= 2 * maxRunSecs`, else it's a
crash leftover the next fire would steal, not a running job) means a headless `bypassPermissions`
run is live right now. Report which.

**Per-fire duration timeline.** Locate today's (or, if empty/absent, the most recent) `$cfg/loom/
automation/logs/daily-<date>.log` and parse its `log()` lines (`YYYY-MM-DD HH:MM:SS <message>`, per
`daily-run.sh`'s `log()`). Pair each `run: cd ... claude -p ...` line with its matching `done (exit
0)` / `FAILED (exit N)` / `watchdog: ... exceeded` line to get that fire's start, end, and result,
and render a Start | End | Duration | Fire | Result table, plus the overall span (first start →
last end) and total busy time. This is what turns "tail the log and eyeball it" into one answer —
skip it only when no log file exists yet (no run has fired under this config dir).

## Step 4 — `--stop`

Uninstall **this config dir's** schedule but keep `config.json` (so a later setup restores the
same targets). Run the same in-flight guard as setup first — unloading a job whose run is live
kills a `bypassPermissions` claude mid-write, so surface a fresh `run.lock` and get a go-ahead
before proceeding. Then compute `$label`/`$slug` from `$cfg` as in setup:

- macOS: `launchctl unload ~/Library/LaunchAgents/"$label".plist 2>/dev/null` then delete that
  plist — plus the legacy `com.loom.daily.plist` only when its runner path points into this `$cfg`
  (see [`references/scheduler-install-and-edge-cases.md`](references/scheduler-install-and-edge-cases.md#darwin-install));
- Linux: strip this slug's marker block from the crontab using the per-slug awk filter (without
  the append) — plus a legacy unsuffixed block via setup's **dedicated legacy pass** (the per-slug
  awk cannot match unsuffixed markers), only when it points into this `$cfg`, both in
  [`references/scheduler-install-and-edge-cases.md`](references/scheduler-install-and-edge-cases.md#linux-install).

Another config dir's schedule (different slug, or a legacy file pointing elsewhere) is never
touched by `--stop`.

Say explicitly that config, logs, stamps, and all harvest/learn ledgers were left untouched.

## Edge cases

See [`references/scheduler-install-and-edge-cases.md`](references/scheduler-install-and-edge-cases.md#edge-cases)
for diagnosing multi-config-dir isolation / `"Not logged in"`, in-flight `run.lock`,
missing `claude`/`jq`, `unknown option '--effort'`, sleep/wake coalescing, watchdog kills
and retries, concurrent slot merge conflicts and crashed-worker claims, dirty
`plugins/<plugin>/`, verdict-neutral email failures (`fail-notify-<date>`), deleted target
projects, and untracked plugins.

## Done when

- The tradeoff statement was made **before** any install; the mode resolved from `$ARGUMENTS`.
- Setup: `config.json` written (validated, backed up when pre-existing), the runner **copied** to
  `$cfg/loom/automation/bin/` (never scheduled from the plugin cache), the schedule installed
  idempotently under the **per-config label** (`com.loom.daily.$slug` / `loom-automate:$slug`),
  the label-collision ownership check passed before any overwrite, any legacy shared-label
  schedule (macOS plist or Linux unsuffixed cron block) migrated only when it points into this
  `$cfg`, and the confirmation + first-run offer printed — the confirmation naming the model,
  effort, per-invocation ceiling, and concurrent-slot count the runs will use, plus the
  notification email (or "email: off") and its Gmail-connector requirement.
- `--status` reported this config dir's schedule liveness (anchored label match), config, stamp,
  the **effective** model / effort / `maxRunSecs` / `concurrency` (defaults substituted for absent
  or invalid keys, not echoed raw), the notification email and any `fail-notify-<date>` marker,
  whether a run is executing right now (`run.lock` freshness), a per-fire duration timeline parsed
  from the newest log, and log tail — without writing anything.
- `--stop` removed only this config dir's schedule and said what was kept.
- Setup and `--stop` checked `run.lock` before replacing the runner or touching the schedule, and
  the runner was installed via temp + `mv`, never an in-place `cp`.
- No other config dir's schedule, state, or credentials were read or modified at any point.
- Zero hardcoded `$HOME/.claude` — `$cfg` throughout.
