#!/usr/bin/env bash
# Pins the retrospective skill's user-facing contract: the retro report template keeps
# planning's run machinery out of its framing, every report variant is specified, and the
# run is graded once by an independent grader with a bounded retry.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SKILL="$SCRIPT_DIR/../skills/retrospective/SKILL.md"
[ -f "$SKILL" ] || { echo "FATAL: $SKILL not found"; exit 1; }

PASS=0; FAIL=0
chk() { local desc="$1"; shift
  if "$@"; then PASS=$((PASS+1)); echo "ok   — $desc"
  else FAIL=$((FAIL+1)); echo "FAIL — $desc"; fi
}
has() { /usr/bin/grep -q -F -- "$1" "$SKILL"; }

ROOT="$(mktemp -d)"; trap 'rm -rf "$ROOT"' EXIT
# The template is the first ```markdown fence under "## What the user sees". Framing
# lines are everything that is not a lesson/change/needs-you item ("- …" or "1. …"):
# the title and the section labels. Item text may use domain words; framing may not.
python3 - "$SKILL" "$ROOT" <<'PY'
import re, sys
from pathlib import Path
text = Path(sys.argv[1]).read_text()
section = text.split("## What the user sees", 1)[1].split("\n## ", 1)[0]
m = re.search(r"```markdown\n(.*?)\n```", section, re.S)
template = m.group(1) if m else ""
Path(sys.argv[2], "template.md").write_text(template)
framing = [l for l in template.splitlines() if l.strip() and not re.match(r"\s*(-|\d+\.)\s", l)]
Path(sys.argv[2], "framing.txt").write_text("\n".join(framing) + "\n")
PY

echo '== The report template =='
chk 'template found under "What the user sees"' test -s "$ROOT/template.md"
for label in 'What the session taught' 'What changed' 'Needs you' 'Ideas for later'; do
  chk "template has the \"$label\" section" /usr/bin/grep -q -F -- "$label" "$ROOT/framing.txt"
done
banned='PASS ·|[0-9]+/[0-9]+ steps|decisions need review|\.mentor/|\blens\b|synthesizer|verifier|Goal check|decision log|Accepted'
chk 'no run machinery in the template framing' sh -c '! /usr/bin/grep -q -E -- "$1" "$2"' _ "$banned" "$ROOT/framing.txt"
chk 'no plan path anywhere in the template' sh -c '! /usr/bin/grep -q -F ".mentor/" "$1"' _ "$ROOT/template.md"
chk 'the ban rule itself is stated' has 'Keep the machinery out of the framing.'
chk 'no text between the start line and the report' has 'send no text at all: not between tool calls'
chk 'the silence rule is restated where work starts' has 'tool calls need no narration'
chk 'no .mentor/ path anywhere in the report' has 'path anywhere in the report**, lesson and change lines included'

echo '== Every report variant is specified =='
for variant in 'One repository, PR opened' 'Several repositories' 'Kept local' 'PR not opened' \
               'Zero changes' 'Failed check' 'Partial coverage' 'Paused' \
               'Mentor issue proposed' 'Mentor issue filed' 'Mentor issue not filed (body below)' \
               'Zero changes, mentor issue only'; do
  # The label ends the cell or opens a parenthesis, so "Zero changes" cannot match a longer row.
  chk "variant: $variant" sh -c '/usr/bin/grep -q -F -e "| $1 |" -e "| $1 (" -- "$2"' _ "$variant" "$SKILL"
done

echo '== The mentor issue needs an explicit yes after the report =='
chk 'mentor is never forked'                has 'never fork it.'
chk 'the question follows the report'       has 'one question follows the report in the same turn'
chk 'filing needs an explicit yes'          has '**File it** (an explicit yes only)'
chk 'headless never files'                  has 'A headless run never asks and never files.'
chk 'a failed grade offers no question'     has 'A failed grade offers no mentor issue question'

echo '== Graded once, independently, with a bounded retry =='
chk 'one independent grader'                has 'dispatch **one independent grader**'
chk 'it overrides the per-step verifier rule' has "overrides"
chk 'the verdict is verdicts/goal.md'       has 'verdicts/goal.md'
chk 'FAIL → fix and re-grade once'          has 're-grade once with a fresh grader'
chk 'second FAIL ends failed, not implemented' has 'set <slug> failed --note'
chk 'the check is never weakened'           has 'Never weaken the check'

echo "RESULT: PASS=$PASS FAIL=$FAIL"
[ "$FAIL" = 0 ]
