# Verify loop — rationale and pass-shaped failure guards

Read this reference when troubleshooting the 5-step verify loop in `console/SKILL.md` or
adapting it for multi-pane, own-loop, or split-pane workspaces.

## Step 1 — Isolated sandbox notes {#step-1-notes}

- **Always open with `tmux -L _tmuxdesign_sbx kill-server 2>/dev/null`:** if an earlier
  run aborted before teardown, `new-session` fails with `duplicate session: _sbx`, `&&`
  skips capture, and subsequent commands quietly read the stale session from an older
  width.
- **Why `| cat; sleep 60` is load-bearing:** one-shot renderers exit immediately (destroying
  the pane before capture without `sleep 60`), and `| cat` puts stdout behind a pipe just
  like `viddy`, exercising the real non-TTY color path (rule 3).
- **Empty capture assertion (`tr -d '[:space:]' | grep -q .`):** a blank or cleared pane
  exits 0 with empty/whitespace lines, mimicking a clean pass when a renderer exited early.
  Stderr also lands in the pane capture, so printing `$cap` after the guard usually shows
  the error directly.
- **`sed -n l`, never `cat -A`:** `cat -A` is GNU-only and fails on macOS (`illegal
  option -- A`); `sed -n l` portably renders real escapes as `\033[1m…`.
- **Ambient leak check (`tmux has-session -t _sbx` without `-L`):** checks the user's live
  server in case an improvised command omitted `-L _tmuxdesign_sbx`.
- **Borders & status bar:** `capture-pane` returns pane content only; verify chrome via
  the read-only-attach probe in `decorate/references/tmux-chrome.md`.

## Step 2 — Width, resize, precedence, and row-budget notes {#step-2-notes}

- **Why `check_cols.py` (never `awk length()` or SGR-only strip):** `awk length()` counts
  bytes (a 96-col `─` divider is 288 bytes), Python `len()` counts code points, and
  SGR-only stripping leaves OSC-8 hyperlink URLs in the width. `check_cols.py` uses the
  kit's `vlen()`. Silence + exit `0` (accumulated in `rc`, never relying on the last
  iteration's status) is the pass.
- **Resize half:** run the real `viddy -p --unfold` wrapper (tmux reflows static one-shot
  text identically with or without `--unfold`). Assert both captures are non-empty and
  non-identical (`[ "$wide" = "$narrow" ]` catches a resize that never reached the pane),
  then read the top lines to verify the header block did not gain extra wrapped rows at 60.
- **Width precedence:** `TMUX_PANE_WIDTH` first, then
  `tmux display -p -t "$TMUX_PANE" '#{pane_width}'` (`-t "$TMUX_PANE"` is load-bearing —
  untargeted `display -p` reads the *focused* pane). Neither `tput cols` (80 from terminfo)
  nor `COLUMNS`/`LINES` (full pane size from viddy, consulted only when `$TMUX_PANE` is
  unset) is primary. Probe that `TMUX_PANE_WIDTH=60` vs `160` actually moves output (or
  point the sweep at the project renderer's own knob). Note the second pass-shaped failure
  hidden in that precedence: `TMUX_PANE_WIDTH` outranks every other source and the sandbox
  exports no `COLUMNS`, so a sweep can move the knob, pass, and never once exercise the
  branch production takes.
- **Row budget:** run *after* the column sweep is green (wrapped lines add rows). Match
  `reserve` to the wrapper's actual flags (`viddy` default = 4, `viddy -t` = 1, `watch -c`
  = 2, own loop = 0), probe `TMUX_PANE_HEIGHT=12` vs `30` so an ignored height knob cannot
  pass silently, and note that `wc -l` counts newlines (a final line missing `\n`
  undercounts by 1).
- **What `check_cols.py` does NOT prove:** column alignment (an over-measured cell makes a
  row short/crooked while still fitting), and running it on `capture-pane` output (already
  hard-wrapped at pane width without `-J`) always passes — run it on renderer **stdout**.

## Step 3 & Step 4 — Multi-pane respawn and live verification notes {#step-3-4-notes}

- **Why respawn (`respawn-pane -k`), never Ctrl-C + `send-keys`:** if the old process is
  mid-child-call, Ctrl-C is swallowed and typed text lands inert. Caveat: a respawned pane
  has no shell underneath, so quitting shows "Pane is dead" until next workspace launch.
- **Empty `#{pane_start_command}` is a finding, not a pass:** panes started as a shell and
  fed commands via `send-keys` (how tmuxp builds panes, verified on 3.7b) report an empty
  `#{pane_start_command}`. Enumerate affected panes from `.tmuxp.yaml` / launcher instead;
  expect the count to match every view argument the renderer serves. A bulk `reload`
  subcommand printing `reloaded 6 panes` satisfies respawn only — every pane still needs a
  live capture.
- **`#{pane_dead}` and `#{window_active_clients}`:**
  - A crashed renderer yields an empty `capture-pane` with exit 0 and `#{pane_current_command}`
    reading `sh`/`printf` — `#{pane_dead}` and `#{pane_dead_status}` catch it immediately.
  - An own-loop pane gated on `#{window_active_clients}` legitimately paints blank in
    unviewed windows (`pane_dead` = 0, exit 0). Follow "Verifying an own-loop pane inside a
    live, multi-window session" in `references/verifying-pane-shapes.md`.
- **Respawn after upstream changes too:** panes refresh every 90–120s (rule 8), so after a
  fixed credential or recovered service, respawn instead of waiting for an indeterminate
  frame. Exception: **two-clock** own-loop panes (`decorate/references/primitives.md`)
  repaint cached stale data immediately on respawn — run one-shot mode to fetch
  synchronously and check `freshness()` instead of motion.

## Step 5 — Sibling panes after a split {#step-5-notes}

Diff `list-panes` geometry against pre-split geometry and `capture-pane -e -p` every pane
whose dimensions changed. No respawn is needed if the renderer reads `$TMUX_PANE` on next
refresh, but capture matters because content-fit renderers truncate cleanly rather than
scrolling, silently hiding bottom rows.
