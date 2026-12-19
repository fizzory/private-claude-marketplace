# Console design standard — detailed guidance

Read this reference when building or modifying a non-default pane shape (own-loop,
keystroke-driven, non-Python renderer, pane keybindings, split panes, or viddy fallbacks).

## Rule 2 — Own-loop, keystroke-driven panes, and viddy fallbacks {#rule-2-details}

- **Why `--unfold` (`-w`) is mandatory:** without it, shrinking a live pane causes `viddy`
  to wrap its stale-width last frame instead of cropping it, garbling a 3-row header into
  5 rows for up to a full refresh cycle (verified in sandbox). Add `--no-title` (`-t`)
  only when the renderer draws its own liveness signal (`freshness()` or a pane title) —
  viddy's own header does not count down (two captures 6s apart are byte-identical).
- **Own-loop carve-out:** allowed *only* when motion **encodes data** *and* the paint
  cadence must exceed the data cadence. Anything short of both uses `viddy`. Read
  "Status-driven animated glyphs" in
  `<tmux-design-root>/skills/decorate/references/primitives.md` before writing the first
  line, and verify via "Verifying an own-loop pane" in
  `references/verifying-pane-shapes.md`.
- **Keystroke-driven panes (gum prompts, menu loops, curses TUIs):** repaint on input, not
  on a clock, so there is no wrapper and no interval. Rules 1, 3, 4, and 5 still apply.
  Because there is no `watch-*` wrapper, set force-color and theme environment variables
  (`CLICOLOR_FORCE=1` for gum, `TMUX_DESIGN_THEME`) on the tmuxp entry or inside the TUI
  script itself. Verify via `references/verifying-pane-shapes.md`.

### If `viddy` isn't installed {#viddy-fallback}

Check `command -v viddy` before promising a refresh loop. If missing, offer to install it
(`brew install viddy`, or `go install github.com/sachaos/viddy@latest`). Until then, fall
back in this order (both redraw in place without blanking):

1. `watch -c -n <secs> <cmd>` — `-c` preserves ANSI codes; without it the pane goes
   monochrome (violating rule 3).
2. `while :; do tput cup 0 0; <cmd>; tput ed; sleep <secs>; done` — homes cursor and
   erases down. Never `clear`; the blank frame between redraws is the flicker.

If a redraw still tears, wrap it in synchronized output: `printf '\033[?2026h'` before and
`printf '\033[?2026l'` after (tmux passes through from 3.7+ and ignores harmlessly before).

## Rule 3 — When to load `decorate` {#rule-3-decorate-triggers}

Load the `decorate` skill *before* typing the next command whenever you are about to:

1. Set `status-*`, `window-status-*`, or `pane-border-*`;
2. Write a literal `colour###` or `#rrggbb` anywhere;
3. Name a color for a **TUI you are writing** (curses `init_pair`, an attribute table, or
   any widget-layer color constant — declared once at startup and referenced everywhere,
   so retrofitting later rewrites every call site);
4. Write a `#()` status-line helper (`scripts/status-<name>`): have it emit plain text and
   let the tmux format color it, or use `#[fg=…]` resolved from the loaded theme.

Two cheap answers from `decorate` up front: which theme (light vs dark terminal cannot be
auto-detected) and `tmux setenv -g TMUX_DESIGN_THEME <name>` so panes and chrome agree.

## Rule 7 — Renderer reuse, foreign-language width traps, and check rationale {#rule-7-details}

- **Inherit the loader, never blind-copy the invocation:** extending an existing
  `scripts/*view*.py` / `*pane*.py` keeps its data loader without duplicating parsing,
  keeping its default output unchanged and adding a flag/subcommand. Always re-check a
  sibling `scripts/watch-*` wrapper's flags against rule 2 (`-w`/`--unfold`).
- **Why shell/jq padding fails silently:** under bash 3.2 on `日本語` (3 chars, 9 bytes,
  6 display columns), `${#s}` returns 3 (9 in `sh`/`dash`), `printf '[%-10s]'` emits
  `[日本語 ]` (only 1 space because `printf` budgets bytes), `${s: -N}` slices characters,
  and jq `.[0:N]` / `+ "   "` pad by code points. All four look right on ASCII data. Move
  width-sensitive rows into a small `python3 -` heredoc importing the copied kit, or emit
  unpadded fields into a Python formatter, then prove it with the `WIDTH_FIXTURE` check
  (ensure the renderer actually reads the fixture into a row).
- **Why the Python reuse check is structured the way it is (and why Step 2 can't replace it):**
  - **Not redundant with Verify Loop Step 2:** a fresh renderer easily re-derives
    `vlen(s) = len(ANSI_RE.sub("", s))`, which counts *characters* after stripping SGR:
    `⛔ blocked` measures 9 instead of 10, and an OSC-8 linked cell measures its whole URL.
    Every column padded with it is crooked in the exact way rule 4 exists to prevent, and
    it stays invisible for as long as the data is ASCII — which is why the verify loop's
    width check can't stand in for rule 7's reuse check. Step 2 proves the file fits
    *today's* rows; it says nothing about the row that arrives next month carrying an
    emoji or a CJK product name.
  - **Scope:** runs on *any renderer you authored this pass* (starter copy or from-scratch
    TUI), excluding only a pre-existing renderer you extended.
  - **Unguarded padding line:** `.ljust|.rjust|.center|{:<N}` runs outside the
    `cluster_width` guard because hand-padding inside a kit copy is otherwise invisible
    (and returns zero hits on `renderer_template.py` and `check_cols.py`).
  - **Curses guard:** keys off missing `TMUX_DESIGN_THEME|role_index` rather than digit
    literals — rewriting `212` as `curses.COLOR_MAGENTA` leaves the pane just as
    un-themeable, so a digit-anchored pattern would only teach laundering it; keying off
    the missing theme guard catches raw indices and `curses.COLOR_*` constants alike.
  - **Raw SGR `;` requirement:** avoids false positives on constants like `PORT = "8080"`.
  - **Shell/jq hits:** read hits rather than just counting them — `printf '%-8s'` on a
    fixed ASCII id (short git SHA, AWS region) is fine; any field that can hold a name,
    path, branch, or status glyph belongs in the Python formatter, and raw SGR hits
    (confirmed by `grep -c TMUX_DESIGN_THEME "$r"` == 0) belong in `decorate`.
  - A silent check still deserves one read of the padding path to make sure no unused
    `cluster_width` sits beside an ASCII-only padding call.

## Rule 9 — Keybindings, visibility, collisions, and persistence {#rule-9-keybindings}

Read "keybinding" as the pane's **whole keymap** (both tmux `bind-key`s and a
keystroke-driven TUI's own keys; TUI-internal keys only omit the server-persistence half).

1. **Advertise in the content:** print a hint row in the kit's `DIM` role (e.g.
   `prefix+h → tree view`) so `capture-pane -e` can verify it and theme swaps preserve it.
   A `[bars]`/`[tree]` pane-title suffix is optional when `pane-border-status top` is
   active, never a substitute: `pane-border-status` defaults to `off`, `capture-pane`
   never returns borders, and `display -p '#{pane_title}'` returns the title regardless
   — so a title-only hint can be set, confirmed, and shipped invisible (verifying chrome
   requires the read-only-attach probe in `decorate/references/tmux-chrome.md`).
2. **Budget its row unconditionally across every view branch** (even when the pane looks
   roomy, to avoid triggering viddy's scrollbar wrap-feedback cycle).
3. **Update every doc surface in one pass and prove with a two-sided grep:** surfaces a
   renamed pane, wrapper, view flag, or binding hides in: `.tmuxp.yaml` (or launcher
   script), `scripts/watch-<name>`, renderer filename and **every view argument it
   serves**, the repo file holding `bind-key`, the pane's hint row, and project
   inventories (`AGENTS.md`, `CLAUDE.md`, README pane tables). Prove the sweep by grepping
   the **old** name expecting zero *and* the **new** name expecting ≥1 (zero on both means
   your pattern was wrong).
4. **Choose the key from the tradeoff, not a hunch — there are three shapes and no default
   worth recommending blind** (present the tradeoff rather than labeling one "recommended"):
   - `bind -T prefix <k>`: collision-safe in prefix table, two keystrokes, needs hint.
   - `bind -n <k>`: one keystroke, steals the key from every program in every pane.
   - `bind -n <k> if-shell -F '<pane condition>' '<action>' 'send-keys <k>'`: one keystroke
     without theft, requires an exact pane condition.
   - **Terminal/keyboard reachability (4th axis):** `send-keys` injects downstream of the
     terminal emulator. Function keys, PageUp/PageDown, and `⌥`-combinations are often
     eaten by macOS/terminal emulators. Prefer a plain letter or `Ctrl`-letter (or ship one
     as an alias), read "Keys that do not arrive the way you think" in
     `references/verifying-pane-shapes.md`, and advertise *that* key.
   - **Collision check:** `tmux list-keys -T prefix | grep -E "^bind-key +-T prefix +<k> "`
     (do NOT run `tmux list-keys -T prefix <k>` — it prints nothing and exits 0 in 3.7b
     regardless of whether `<k>` is bound). Key tables are server-wide across all sessions.
5. **Persist outside tmuxp:** tmuxp has no YAML key for keybindings (`options:` /
   `global_options:` map to `set-option` only, 1.74.0 `workspace/builder/classic.py`), and
   key tables are server state. Put `bind-key` in a repo-owned file sourced by the
   launcher after `tmuxp load`, or generated for the user's config. Confirm with
   `list-keys` on the **user's** server, and verify via "Verifying a pane keybinding" in
   `references/verifying-pane-shapes.md` (deliberately no `audit` sweep because
   `list-keys` cannot tell which pane a binding targets).

## Actions — Split panes (`setup`) and upfront shape questions (`redesign`) {#actions-details}

- **Splitting a pane into a running window (`setup`):** `tmux split-window` takes all new
  rows from the split pane without rebalancing. Explicitly resize
  (`tmux resize-pane -t <pane> -y <rows>` or `select-layout`), persist in the **window's**
  `options:` (`main-pane-height` / `main-pane-width`, because tmuxp splits carry no
  per-pane size argument), and verify the shrunk sibling in Verify Loop step 5.
- **Measuring real estate (`redesign` step 2):** subtract the wrapper's cut (`viddy` takes
  4 rows + 1 scrollbar column when full; `viddy -t` takes 1 row; `pane-border-status top`
  takes 1 row) and measure *after* loading chrome (`decorate/references/primitives.md`).
- **Keystroke-driven TUI (`redesign` step 3) — settle three questions before coding:**
  1. Does any selection level open a detail view, and what is its two-column width budget?
     (No wrapper cut, only `pane-border-status`, but a split halves the tree's columns.)
  2. What happens on `KEY_RESIZE`? (Curses does not re-lay-out automatically.)
  3. Which keys are advertised, and where is the hint row budgeted on every view branch?
- **Own-loop pane (`redesign` steps 3–4):** read "Status-driven animated glyphs"
  (`decorate/references/primitives.md`) before coding; budget without viddy's cut; `exec`
  the loop directly with its one-variable viddy fallback; verify via "Verifying an
  own-loop pane" in `references/verifying-pane-shapes.md` (standard verify step 2 hangs on
  an own loop).

## Audit — `viddy --unfold` sweep rationale {#audit-unfold-sweep}

- **`find` + zero-file guard, never a bare glob:** in a workspace with no `scripts/watch-*`
  (e.g. layout kept in a launcher script), `for f in scripts/watch-*` fails silently two
  ways: under `sh`/`bash` it iterates once over the literal unmatched pattern, finds no
  `viddy`, and exits clean having examined nothing; under `zsh` `nomatch` aborts the
  command outright before `2>/dev/null` can help. Because missing `--unfold` only surfaces
  on live resize, an empty file list must never look like a pass.
- **Match both spellings including clustered short flags (`-pw`):** failing to match `-w`
  or `-pw` flags already-compliant wrappers and teaches you to ignore the sweep.
- **Skip files that never invoke `viddy`:** prevents flagging the sanctioned `watch -c`
  fallback.
- **Cut at ` -- ` (`${line%% -- *}`):** everything after ` -- ` is the renderer's argv
  (e.g. `viddy -p -n 90 -- wc -w file` lacks `--unfold`, yet a whole-line match sees
  `wc -w` and reports a false pass).
