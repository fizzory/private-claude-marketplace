#!/usr/bin/env bash
# assemble.sh: build REVIEW_DIR/review.html from REVIEW_DIR/_ids.md, the plan copy _plan.md (or
# --plan PATH) and the authored parts under REVIEW_DIR/_parts/ (previewing SKILL.md §3,
# references/page-contract.md §1). It writes the scaffold itself: head, sidebar, change strip, card
# shells, To review and footer, with the page assets inlined; it also records the page line in _built.md.
#
#   assemble.sh REVIEW_DIR [--plan PLAN.md]
#
# Exit 0 on success, 1 when a part _ids.md names is missing, 2 on bad usage or no python3.
set -eu
here="$(cd "$(dirname "$0")" && pwd -P)"
[ $# -ge 1 ] || { sed -n '7p' "$0" | sed 's/^# //' >&2; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "assemble.sh: python3 is required" >&2; exit 2; }
export PYTHONDONTWRITEBYTECODE=1
exec python3 "$here/pagekit.py" assemble "$@"
