# `loom:automate` — OS schedule templates, legacy migration, and edge cases

Read this reference during **Step 2.4 (Install the schedule)**, **Step 3/4 legacy checks**,
or when diagnosing **Edge cases** in `automate`.

## Label-collision ownership guard {#ownership-guard}

Two config dirs with the same basename (e.g. `~/.claude` and `~/work/.claude`) produce the
same `$slug`. Guard any overwrite by confirming the existing schedule already points to
this `$cfg`'s runner:

```bash
# Re-derive $slug/$label in each fresh Bash invocation.
slug="$(basename "$cfg" | sed 's/^\.*//; s/[^A-Za-z0-9-]/-/g')"
label="com.loom.daily.$slug"
plist=~/Library/LaunchAgents/"$label".plist
if [ -f "$plist" ] && ! grep -qF "$cfg/loom/automation/bin/daily-run.sh" "$plist"; then
  echo "ABORT: $label already belongs to a different config dir — rename one config dir instead of silently stealing its schedule"; exit 1
fi
```

(Linux equivalent: extract `crontab -l | sed -n "/loom-automate:$slug >>>/,/loom-automate:$slug <<</p"` and require it to contain `$cfg/loom/automation/bin/daily-run.sh` before replacing.)

## Darwin (`launchd`) install & legacy migration {#darwin-install}

Write `~/Library/LaunchAgents/$label.plist` (idempotent overwrite), substituting every
`<REPLACED: …>` token with resolved absolute values (`launchd` expands neither `~` nor env
vars):

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string><REPLACED: $label></string>
  <key>ProgramArguments</key><array>
    <string>/bin/sh</string><string><REPLACED: absolute $runner path></string>
  </array>
  <key>EnvironmentVariables</key><dict>
    <key>PATH</key><string><REPLACED: $claude_dir>:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin</string>
    <key>CLAUDE_CONFIG_DIR</key><string><REPLACED: absolute $cfg></string>
  </dict>
  <key>StandardOutPath</key><string><REPLACED: $cfg>/loom/automation/logs/launchd.log</string>
  <key>StandardErrorPath</key><string><REPLACED: $cfg>/loom/automation/logs/launchd.log</string>
  <key>StartCalendarInterval</key><dict>
    <key>Hour</key><integer><REPLACED: hour></integer><key>Minute</key><integer><REPLACED: minute></integer>
  </dict>
</dict></plist>
```

Reload the agent and migrate any pre-isolation shared `com.loom.daily.plist` pointing into
**this** `$cfg` (leave untouched and mention if it points to another config dir; always
clear retired `.bak.*` leftovers via `find`, never a bare glob under zsh):

```bash
slug="$(basename "$cfg" | sed 's/^\.*//; s/[^A-Za-z0-9-]/-/g')"
label="com.loom.daily.$slug"
launchctl unload ~/Library/LaunchAgents/"$label".plist 2>/dev/null
launchctl load ~/Library/LaunchAgents/"$label".plist

legacy=~/Library/LaunchAgents/com.loom.daily.plist
if [ -f "$legacy" ] && grep -qF "$cfg/loom/automation/bin/daily-run.sh" "$legacy"; then
  launchctl unload "$legacy" 2>/dev/null; rm "$legacy"
fi
find ~/Library/LaunchAgents -maxdepth 1 -name 'com.loom.daily.plist.bak.*' -delete 2>/dev/null
```

## Linux (`crontab`) install & legacy migration {#linux-install}

Strip-then-append a per-config marker block (`loom-automate:$slug`), then run a dedicated
exact-line pass to strip a legacy unsuffixed `# >>> loom-automate >>>` block *only* if it
points into this `$cfg`:

```bash
claude_dir="$(dirname "$(command -v claude)")"
runner="$cfg/loom/automation/bin/daily-run.sh"
HOUR=$(jq -r '.schedule.hour // 9' "$cfg/loom/automation/config.json")
MINUTE=$(jq -r '.schedule.minute // 0' "$cfg/loom/automation/config.json")
slug="$(basename "$cfg" | sed 's/^\.*//; s/[^A-Za-z0-9-]/-/g')"
( crontab -l 2>/dev/null | awk -v s="$slug" \
    'index($0, "# >>> loom-automate:" s " >>>"){skip=1} !skip; index($0, "# <<< loom-automate:" s " <<<"){skip=0}' ; \
  printf '# >>> loom-automate:%s >>>\n%d %d * * * PATH=%s:/usr/local/bin:/usr/bin:/bin CLAUDE_CONFIG_DIR=%s /bin/sh %s\n# <<< loom-automate:%s <<<\n' \
    "$slug" "$MINUTE" "$HOUR" "$claude_dir" "$cfg" "$runner" "$slug" ) | crontab -

if crontab -l 2>/dev/null | sed -n '/^# >>> loom-automate >>>$/,/^# <<< loom-automate <<<$/p' \
     | grep -qF "$cfg/loom/automation/bin/daily-run.sh"; then
  crontab -l | awk '$0=="# >>> loom-automate >>>"{skip=1} !skip; $0=="# <<< loom-automate <<<"{skip=0}' | crontab -
fi
```

## Edge cases {#edge-cases}

- **Multiple config dirs on one machine:** each install is fully isolated (label/marker,
  runner copy, state, sessions, credentials). A `"Not logged in"` failure means *that*
  config dir has no credentials — run `CLAUDE_CONFIG_DIR=<cfg> claude /login`; credentials
  from another config dir are never reused.
- **Setup or `--stop` while a run is in flight:** a fresh `$cfg/loom/automation/run.lock`
  (`age <= 2 × maxRunSecs`) means a headless `bypassPermissions` run is live; both flows
  surface it and wait for a go-ahead; atomic temp+`mv` keeps a running shell safe if the
  user proceeds.
- **`claude`/`jq` not found at fire time:** PATH is baked at setup; the runner refuses to
  start (exit 1, logged). Fix the binary location and re-run `/loom:automate` (never
  hand-edit the installed runner copy).
- **`error: unknown option '--effort'` (or rejected model id):** parse error before work;
  repeats daily with no self-heal. Upgrade `claude`, or set `"effort": ""` / `"model": ""`
  in `config.json` (effective next fire, no re-install).
- **Machine asleep at fire time:** launchd coalesces missed `StartCalendarInterval` into
  one fire on wake; cron skips. The once-per-day stamp prevents duplicate runs, and
  watermarks self-heal missed days.
- **A run fails / watchdog kill:** success is stamped only when every invocation succeeds.
  A watchdog kill (`watchdog: … exceeded <n>s`) loses at most the one in-flight session
  (finished sessions are committed before ledgering, and a kill before publish is caught
  by the next fire's stranded-bundle publish). Repeated kills on the same session mean
  `maxRunSecs` is too tight. Retry manually anytime via
  `sh "$cfg/loom/automation/bin/daily-run.sh"` (stamp blocks only after a *success*).
- **Concurrent slot conflicts or worker crash:** slots claim distinct sessions under
  `$cfg/loom/learning/<plugin>.json.lock`, work in isolated worktrees, and report via
  sidecar; the orchestrator merges in claim order and writes the ledger only after clean
  merge. A conflicting second slot's cherry-pick is aborted and its claim released
  (requeued for next round/tomorrow, never lost or double-ledgered; `--status`/log readers
  see `slot-N session <id> conflicted on merge — requeued`). A crashed/watchdogged slot
  keeps its claim until `age > 2 × maxRunSecs` so a live straggler's session is never
  reassigned.
- **`plugins/<plugin>/ has uncommitted changes` in learn log:** headless learn refuses to
  mix WIP with automated commits and sets `remaining: 0`; commit or clean manually.
- **Daily report email fails:** verdict-neutral — logged in `stamps/fail-notify-<date>`
  (the runner rebinds its fail marker around the notify fire, and `daily-report`
  self-reports soft failures there too), the day still stamps when the phases succeeded,
  and the log says `daily report email FAILED`. Nothing retries until the next fire.
  Enable the **Gmail connector** (claude.ai → Settings → Connectors) for that config dir's
  account, check `claude mcp list`, and test via `/loom:daily-report`. Absent
  `notify.email` is a clean skip.
- **Target project deleted:** runner logs `"skip harvest"` and continues; remove on next
  setup pass.
- **Nothing tracked:** learn phase no-ops with a log line; `/loom:track <plugin>` fixes it
  without re-setup.
