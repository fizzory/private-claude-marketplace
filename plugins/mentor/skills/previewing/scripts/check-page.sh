#!/usr/bin/env bash
# check-page.sh: the page checks of previewing (references/page-contract.md §8). Prints one OK or BAD
# line per check and WARN for a page over 1 MB. Given a review dir, checks its review.html and reads
# _plan.md and _ids.md beside it for the To review check.
#
#   check-page.sh REVIEW_DIR | PAGE.html
#
# Exit 0 when nothing is BAD, 1 when anything is, 2 on bad usage, no page to check or no python3.
set -eu
here="$(cd "$(dirname "$0")" && pwd -P)"
[ $# -eq 1 ] || { echo "usage: check-page.sh REVIEW_DIR | PAGE.html" >&2; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "check-page.sh: python3 is required" >&2; exit 2; }
exec python3 "$here/pagekit.py" check "$1"
