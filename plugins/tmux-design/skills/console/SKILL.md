---
name: console
description: >-
  Set up, redesign, and audit tmux windows/panes so every surface shows formatted,
  live-refreshing content (tables, gauges, TUIs) — never raw text. Owns pane WIRING and
  verification: tmuxp layouts, viddy/watch refresh, renderer wrappers, lnav formats, and the
  sandbox → respawn → capture loop that makes pane edits appear. Use whenever
  the task touches tmux or tmuxp — adding or changing a window, pane or layout; redesigning what
  a pane displays; adding a hotkey that toggles a pane's view; making
  terminal output "a table"; fixing a flickering, raw, stale or
  monochrome pane; building an lnav log format; or when an edited pane script "isn't showing
  changes". Reach for it even when the user never says "tmux" — "why is my watch pane stale"
  counts. Trigger phrases — "audit my tmux panes", "add a shortcut to this pane",
  setup, redesign, or audit workflows. For how it should LOOK — themes, boxes,
  bars, badges, status-bar and border styling — use the `decorate` skill; a whole-workspace
  polish runs both.
---

# Console design for tmux panes

Set up, modify, and enforce a design standard for tmux windows and the content rendered
inside their panes. **No pane ever shows raw, monochrome, flickering text** — everything
renders through a formatter (table renderer, gum, lnav, viddy) with color, alignment, and
in-place refresh.

## Bundled resource paths

`<tmux-design-root>` in this skill and its references means the absolute plugin root.
Resolve it fresh in each shell invocation: prefer `PLUGIN_ROOT`; accept
`CLAUDE_PLUGIN_ROOT` when Claude Code provides it; otherwise take the absolute path of
this loaded `SKILL.md` from the active-skill context and walk two directories up. Do not
copy the angle-bracket placeholder literally or assume an earlier shell variable persists.

```bash
tmux_design_root="${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT:-}}"
if [ -z "$tmux_design_root" ]; then
  skill_md="/absolute/path/to/the/loaded/skills/console/SKILL.md"
  tmux_design_root="$(cd "$(dirname "$skill_md")/../.." && pwd)"
fi
[ -f "$tmux_design_root/scripts/renderer_template.py" ] \
  || { echo "tmux-design root is unresolved: $tmux_design_root" >&2; exit 1; }
```

For another standalone command block, substitute `<tmux-design-root>` with that resolved
absolute path (or repeat the resolver). For example, the Claude Code compatibility branch
resolves the width checker as `${CLAUDE_PLUGIN_ROOT}/scripts/check_cols.py`; Codex or
Antigravity may provide the identical location through `PLUGIN_ROOT` or the loaded-skill
fallback.

## When NOT to use

- Styling *decisions* — themes, palettes, boxes, charts, status-bar or pane-border
  appearance, popups (use `decorate`; a whole-workspace polish runs both skills in
  sequence).
- Web/GUI frontend work (use frontend-design).
- One-shot script output that never lives in a persistent pane.

## The design standard

Enforce these in every pane you create or touch (for deep edge cases, fallbacks, and
rationale, read [references/design-standard-details.md](references/design-standard-details.md)):

1. **No raw text.** Every pane renders via a formatter (ANSI table renderer, gum TUI,
   lnav with format, or viddy wrapping a one-shot renderer).
2. **No `clear`-loop refreshers.** Wrap one-shot renderers with
   `viddy -p --unfold -n <secs> -- <cmd>` (in-place redraw, `-d` diff-highlight that
   pulses changed cells, scrollable snapshot history — scroll keys live in "Motion,
   repaint, and the wrapper's cut" in `decorate/references/primitives.md`, since
   `viddy --help` documents none of them; `--unfold`/`-w` is mandatory so live pane
   resizes crop instead of garbling wrapped headers; add `--no-title`/`-t` only when the
   renderer draws its own `freshness()` or pane title). Two non-viddy shapes exist:
   - **Own-loop** only when motion encodes data *and* paint cadence exceeds data cadence
     (`decorate/references/primitives.md` + `references/verifying-pane-shapes.md`).
   - **Keystroke-driven** (gum prompts, menu loops, curses TUIs): rules 1, 3, 4, 5 still
     apply; set `CLICOLOR_FORCE=1` / `TMUX_DESIGN_THEME` in the tmuxp entry or script.
   - If `viddy` is missing, offer to install it or use the in-place fallbacks in
     [references/design-standard-details.md](references/design-standard-details.md#viddy-fallback).
3. **Always emit color.** Panes are not TTYs — never rely on auto-detection (`NO_COLOR`,
   `FORCE_COLOR=0`, or empty/`dumb` `TERM` are the opt-outs). Load `decorate` *before*
   setting `status-*`/`window-status-*`/`pane-border-*`, writing any literal `colour###`/
   `#rrggbb`, declaring a TUI color palette (`init_pair`/attribute table), or writing a
   `#()` status helper ([details](references/design-standard-details.md#rule-3-decorate-triggers)).
4. **Tables:** bold header, thin rule, two-space column gaps, right-aligned numerics. Pad
   with display-column math (`vlen()`/`pad()` in `decorate/references/primitives.md`),
   never `len()`. Strip trailing decimal zeros (`60800.00000000` → `60800`); negative
   money as `-$150.78`, never `$-150.78`.
5. **Semantic marks:** `▰▱` proximity gauges, category dots, `∅ none` (dim). Prefer
   locale-stable 1-column marks (`decorate/references/primitives.md`).
6. **Local timestamps** (`12 Jul 19:55`), coloring heartbeats with `ok`/`warn`/`err`
   roles (`freshness()`). Pin a fixed zone only for a single-market clock and label it.
7. **Renderer scripts stay dependency-free** (Python stdlib ANSI). First check `scripts/`
   (`*view*.py`, `*pane*.py`, `watch-*`) and extend existing loaders without breaking
   defaults (re-check copied wrapper flags against rule 2). Otherwise copy the starter:
   ```bash
   cp "<tmux-design-root>/scripts/renderer_template.py" scripts/<name>_view.py
   python3 "<tmux-design-root>/scripts/renderer_template.py" demo
   ```
   It ships `c() role_index() vlen() pad() trunc() sanitize() title() table() panel() divider() spread() bar() sparkline() badge() kv() gauge() freshness() pane_width() pane_height() invalidate_pane_size()` plus theme resolution and local-timezone handling.
   (Richer tools only if installed: `gum viddy lnav jq bat glow`; see
   `decorate/references/tooling.md`.)

   **Non-Python renderers:** shell `${#s}` counts chars (or bytes in `sh`/`dash`),
   `printf` budgets **bytes** (so `printf '[%-10s]'` on `日本語` emits only 1 space), and
   jq `.[0:N]` pads by code points. Never hand-roll shell width math — format
   width-sensitive rows in Python importing the kit, and prove it on a wide-glyph fixture:
   ```bash
   w=100
   <renderer command> | python3 "<tmux-design-root>/scripts/check_cols.py" "$w" --reserve 1
   WIDTH_FIXTURE='⛔ blocked  日本語製品  🧑‍🌾 farmer' \
     <renderer command> | python3 "<tmux-design-root>/scripts/check_cols.py" "$w" --reserve 1
   ```
   (Ensure the renderer actually reads `WIDTH_FIXTURE` into a row; silence + exit 0 on both
   is the pass.)

   **Reuse check (Python/curses — never re-derive kit helpers; not redundant with Verify Loop Step 2 because a re-derived `def vlen` without `cluster_width` stays invisible on ASCII data):**
   ```bash
   r=scripts/<name>_view.py                    # any renderer you WROTE this pass — the starter copy,
                                               # or a from-scratch TUI; not one you merely extended
   [ -f "$r" ] || echo "MISSING: $r"           # a typo'd path must not read as a clean run
   grep -q 'def cluster_width' "$r" \
     || grep -nE '^ *def (vlen|pad|trunc)\b' "$r" | sed 's/^/re-derived width math /'
   grep -nE '^[A-Z][A-Z0-9_]* *= *"[0-9]+(;[0-9]+)+"' "$r" | sed 's/^/raw SGR palette /'
   grep -nE '\.(ljust|rjust|center)\(|\{:[<>^][0-9]' "$r" | sed 's/^/hand-rolled padding /'
   grep -qE 'TMUX_DESIGN_THEME|role_index' "$r" \
     || grep -nE 'init_pair\(|init_color\(|COLOR_(BLACK|RED|GREEN|YELLOW|BLUE|MAGENTA|CYAN|WHITE)' "$r" \
        | sed 's/^/unthemed curses palette (see "Curses renderers" in decorate\/references\/palette.md) /'
   ```
   **Reuse check (shell/jq renderers — run whenever `$r` is not Python):**
   ```bash
   r=scripts/<the renderer you edited>         # re-stated: separate Bash call
   [ -f "$r" ] || echo "MISSING: $r"
   grep -nE '\\033\[|\\e\[[0-9;]*m' "$r" | sed 's/^/raw SGR palette /'
   grep -nE '%-[0-9]+s|\$\{#|\$\{[A-Za-z_][A-Za-z0-9_]*: *-?[0-9]' "$r" \
     | sed 's/^/shell width math /'
   grep -nE '\.\[0:[^]]+\]|\+ *" +"\)' "$r" | sed 's/^/jq width math /'
   ```
   Read hits in context ([details](references/design-standard-details.md#rule-7-details)):
   take width helpers from the kit and color literals to `decorate`.
8. **Refresh cadence matches data cadence** (90s fast, 120s+ slow; fetch only what the
   pane displays).
9. **A keybinding advertises itself, and outlives the server.** Covers the whole keymap
   (tmux `bind-key`s and TUI keys): advertise in pane content (`DIM` role; title suffix is
   never a substitute), budget its row unconditionally across every view branch, update
   every doc/config surface in one pass (proved by two-sided grep: old=0, new≥1), pick a
   reachable key (`bind -T prefix` / `bind -n` / conditional; avoid terminal-eaten F-keys /
   PageUp / `⌥`; check collisions with `tmux list-keys -T prefix | grep -E "^bind-key +-T prefix +<k> "`),
   persist `bind-key` outside tmuxp in a launcher-sourced file, and verify via
   `references/verifying-pane-shapes.md`
   ([full rule 9 guide](references/design-standard-details.md#rule-9-keybindings)).

A finished workspace has `.tmuxp.yaml` (or launcher), one `scripts/watch-<name>` wrapper
per non-interactive pane, and one shared renderer with mode arguments.

## Actions

### setup — add a window or pane

1. Read or create `.tmuxp.yaml` (launched via `tmuxp load`).
2. Layout: `main-vertical` + `main-pane-width` (interactive focus) or `main-horizontal` +
   `main-pane-height` (log-dominant).
3. Add a `scripts/watch-<name>` wrapper per non-interactive pane:
   ```zsh
   #!/bin/zsh
   # <what this pane shows>, refreshed in place by viddy every <N>s.
   cd "$(dirname "$0")/.." || exit 1
   exec viddy -p --unfold -n <N> -- <one-shot renderer command>
   ```
4. Build the renderer per the standard, then run the **verify loop**. If splitting an
   existing pane, explicitly resize, persist size in window `options:`, and verify
   siblings ([details](references/design-standard-details.md#actions-details)).

### redesign — reformat an existing pane

1. Locate: `tmux list-panes -s -t <session> -F "#{window_name} #{pane_id} #{pane_current_command}"`.
2. Read wrapper/source, measure `tmux display -p -t <pane> "#{pane_width}x#{pane_height}"`,
   subtract wrapper/chrome cuts *after* loading chrome (`decorate/references/primitives.md`),
   and size tables/truncation to fit — a table that wraps is worse than the raw text it
   replaced.
3. Settle the pane shape before coding (one-shot vs own-loop vs keystroke-driven — read
   [actions details](references/design-standard-details.md#actions-details) for the 3
   upfront keystroke-TUI questions and own-loop rules) and extend existing loaders.
4. Rewire wrapper (`exec viddy … -- <renderer>`, or `exec` the own-loop directly with its
   viddy fallback) and run the **verify loop** (or `references/verifying-pane-shapes.md`
   for own-loop/keystroke/bind-key panes).

### audit — enforce the standard across a session

1. `tmux list-panes -s -t <session> -F "#{window_name} #{pane_id} #{pane_current_command}"`.
2. `tmux capture-pane -e -p -t <pane>` for each; flag monochrome output, `clear`-loops,
   wall-of-text (no table/section structure), raw `tail`/`cat` panes, non-local
   timestamps, flicker-prone full-redraw loops, hand-rolled width math (rule 7 checks),
   and `viddy` without `-w`/`--unfold`:
   ```bash
   # Source the file list from the LIVE panes first, and fall back to the glob — a workspace that
   # keeps its layout in a launcher script instead of .tmuxp.yaml has no scripts/watch-* at all.
   files=$(tmux list-panes -s -t <session> -F '#{pane_start_command}' \
           | tr -s ' "' '\n' | grep -E '\.(sh|py|zsh)$|watch-' | sort -u)
   [ -z "$files" ] && files=$(find scripts -maxdepth 1 -name 'watch-*' 2>/dev/null)
   [ -z "$files" ] && echo "SWEEP FOUND NO FILES — enumerate from the launcher before reporting a pass"
   for f in $files; do
     [ -f "$f" ] || continue
     line=$(grep -m1 'viddy' "$f") || continue          # non-viddy wrappers aren't rule 2 violations
     printf '%s\n' "${line%% -- *}" \
       | grep -qE -- '--unfold|(^|[[:space:]])-[a-z]*w([[:space:]]|$)' || echo "$f"
   done
   ```
   (Why each line of this sweep is load-bearing — `find` vs bare glob, clustered `-pw`,
   non-viddy skip, cutting at ` -- `:
   [references/design-standard-details.md](references/design-standard-details.md#audit-unfold-sweep).)
3. Report a formatted per-pane verdict table, then fix via **redesign** on request.

## The verify loop (critical — do not skip)

Editing a script never updates a running pane. After any change, run all applicable steps
(rationale & troubleshooting in
[references/verify-loop-details.md](references/verify-loop-details.md)):

1. **Isolated sandbox** (always use `-L _tmuxdesign_sbx` and assert non-empty capture,
   real SGR escapes via portable `sed -n l`, and no ambient `_sbx` leak):
   ```bash
   tmux -L _tmuxdesign_sbx kill-server 2>/dev/null
   tmux -L _tmuxdesign_sbx -f /dev/null new-session -d -s _sbx -x <w> -y <h> \
     "<renderer command> | cat; sleep 60" \
     && sleep 5 && cap=$(tmux -L _tmuxdesign_sbx capture-pane -e -p -t _sbx)
   tmux -L _tmuxdesign_sbx kill-server
   printf '%s' "$cap" | tr -d '[:space:]' | grep -q . \
     || echo "EMPTY CAPTURE — this step proved nothing"
   printf '%s\n' "$cap" | head -30
   printf '%s\n' "$cap" | sed -n l | head -5
   tmux has-session -t _sbx 2>/dev/null && echo "LEAKED: _sbx is on the AMBIENT server — you dropped -L"
   ```
2. **Width, resize, width-knob, and row-budget checks** (on renderer stdout, never on
   already-wrapped `capture-pane` output; run width before row budget):
   ```bash
   check="<tmux-design-root>/scripts/check_cols.py"
   rc=0
   for w in 60 100 160; do
     TMUX_PANE_WIDTH=$w <renderer command> | python3 "$check" "$w" --reserve 1 || rc=1
   done
   [ "$rc" = 0 ] || echo "width check FAILED at one or more widths"
   a=$(TMUX_PANE_WIDTH=60 <renderer command> | head -3); b=$(TMUX_PANE_WIDTH=160 <renderer command> | head -3)
   [ "$a" = "$b" ] && echo "width knob IGNORED — this sweep is measuring one width three times"

   tmux -L _tmuxdesign_sbx kill-server 2>/dev/null
   tmux -L _tmuxdesign_sbx -f /dev/null new-session -d -s _sbx -x 100 -y 30 \
     "viddy -p --unfold -n 2 -- <renderer command>" && sleep 3 \
     && wide=$(tmux -L _tmuxdesign_sbx capture-pane -e -p -t _sbx)
   tmux -L _tmuxdesign_sbx resize-window -t _sbx -x 60 && sleep 3 \
     && narrow=$(tmux -L _tmuxdesign_sbx capture-pane -e -p -t _sbx)
   tmux -L _tmuxdesign_sbx kill-server
   for c in "$wide" "$narrow"; do
     printf '%s' "$c" | tr -d '[:space:]' | grep -q . || echo "EMPTY CAPTURE — this half proved nothing"
   done
   [ "$wide" = "$narrow" ] && echo "IDENTICAL at 100 and 60 — resize never reached the pane"
   printf '%s\n' "$wide" | head -5; printf '%s\n' "$narrow" | head -5   # same header row count

   reserve=4                    # viddy default 4; viddy -t 1; watch -c 2; own loop 0
   hrc=0
   for h in 30 20 12; do
     n=$(TMUX_PANE_HEIGHT=$h <renderer command> | wc -l)
     [ "$n" -le "$((h - reserve))" ] || { echo "rows: $n > $((h - reserve)) at h=$h"; hrc=1; }
   done
   a=$(TMUX_PANE_HEIGHT=12 <renderer command> | wc -l); b=$(TMUX_PANE_HEIGHT=30 <renderer command> | wc -l)
   [ "$a" = "$b" ] && { echo "height knob IGNORED — one height measured three times"; hrc=1; }
   [ "$hrc" = 0 ] || echo "row check FAILED"
   ```
   (Width source order: `TMUX_PANE_WIDTH` → `tmux display -p -t "$TMUX_PANE" '#{pane_width}'`;
   see [details](references/verify-loop-details.md#step-2-notes).)
3. **Enumerate and respawn every affected pane** (`tmux respawn-pane -k -t <pane_id> "<abs cmd>"`,
   never Ctrl-C + `send-keys`):
   ```bash
   edited=scripts/<the file you changed>
   pat=$(printf '%s\n' "$edited" $(grep -rl "$(basename "$edited")" scripts/watch-* 2>/dev/null) \
        | xargs -n1 basename | sort -u | paste -sd'|' -)
   tmux list-panes -s -t <session> \
     -F '#{pane_id} #{pane_dead} #{window_active_clients} #{pane_start_command}' \
     | grep -E "$pat"
   ```
   An empty result is a finding (tmuxp `send-keys` panes have blank `pane_start_command`)
   — enumerate from `.tmuxp.yaml`/launcher instead. A bulk `reload` counts respawns, not
   verified captures.
4. **Verify live — every pane id from step 3:** `sleep 5 && tmux capture-pane -e -p -t <pane_id>`.
   Confirm new render, expected `#{pane_current_command}`, and `#{pane_dead}` == `0` (check
   `#{window_active_clients}` for blank own-loop panes in unviewed windows). Respawn after
   upstream recoveries too (except two-clock own-loop panes: run one-shot mode and check
   `freshness()`).
5. **If the change split a pane, verify shrunk siblings too:** diff pre/post `list-panes`
   geometry and `capture-pane -e -p` every resized sibling to catch silent bottom-row
   truncation.

### Verifying a pane that never settles

Own-loop, keystroke-driven, and `bind-key` panes each break parts of the loop above —
read `<tmux-design-root>/skills/console/references/verifying-pane-shapes.md` and follow
the matching subsection.

## Log-viewer panes (lnav)

Raw log lines in an lnav pane violate the standard — write a format file per
[references/lnav-formats.md](references/lnav-formats.md) (schema, mutually-exclusive regex
trap, headless install + SQL validation loop).

## Done when

- Every pane the edit reaches — enumerated per verify-loop step 3, not just the one you
  were reading — shows colored, structured content live in the real session, with
  `#{pane_dead}` 0 (verified by `capture-pane -e`, not assumed from a file edit or a
  reload's pane count).
- `.tmuxp.yaml` + wrapper scripts reproduce the design on the next `tmuxp load`, and every
  doc surface rule 9 enumerates names the pane as it is now — proved by the two-sided grep
  (old name zero, new name non-zero).
- Any keybinding added is visible in the pane's own content, persisted in a file the
  launcher reloads (tmuxp cannot carry it), and was driven through a real attached client
  — not inferred from `list-keys` in the sandbox or a title suffix. Every advertised key
  is a plain letter/`Ctrl`-letter (or has one as an alias).
- No `clear`-loops, no raw-text panes, timestamps localized, palette consistent.
