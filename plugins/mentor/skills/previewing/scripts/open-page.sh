#!/usr/bin/env bash
# open-page.sh: record end: in _built.md, then open a review page the way mentor opens plans
# (previewing SKILL.md §5).
# MENTOR_PLAN_OPEN=off|0|false|no keeps headless runs and tests out of the user's browser;
# MENTOR_PLAN_OPENER=vscode|system|auto picks the opener (auto prefers Google Chrome).
#
#   open-page.sh PAGE.html
set -u
[ $# -eq 1 ] || { echo "usage: open-page.sh PAGE.html" >&2; exit 2; }
# Record end: in _built.md beside the page, so the build time includes the look and the open.
built="$(dirname "$1")/_built.md"
if [ -f "$1" ]; then { grep -v '^end: ' "$built" 2>/dev/null; printf 'end: %s\n' "$(date '+%Y-%m-%d %H:%M:%S')"; } > "$built.new" && mv "$built.new" "$built"; fi
case "${MENTOR_PLAN_OPEN:-}" in off|0|false|no) echo "not opened (MENTOR_PLAN_OPEN=off): $1"; exit 0 ;; esac
case "${MENTOR_PLAN_OPENER:-auto}" in
  vscode) for b in "${MENTOR_PLAN_VSCODE_BIN:-}" code code-insiders cursor windsurf codium; do
            [ -n "$b" ] && command -v "$b" >/dev/null 2>&1 && { "$b" -r "$1"; echo "opened: $1"; exit 0; }; done ;;
  system) ;;
  *) if command -v open >/dev/null 2>&1 && open -a "Google Chrome" "$1" 2>/dev/null; then echo "opened: $1"; exit 0; fi
     for b in google-chrome google-chrome-stable chromium chromium-browser; do
       command -v "$b" >/dev/null 2>&1 && { "$b" "$1" >/dev/null 2>&1 & echo "opened: $1"; exit 0; }; done ;;
esac
{ command -v open >/dev/null 2>&1 && open "$1"; } || { command -v xdg-open >/dev/null 2>&1 && xdg-open "$1"; } \
  || { command -v wslview >/dev/null 2>&1 && wslview "$1"; } || { echo "open it: $1"; exit 0; }
echo "opened: $1"
