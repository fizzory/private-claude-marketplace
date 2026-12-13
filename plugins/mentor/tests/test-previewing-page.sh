#!/usr/bin/env bash
# Checks for previewing's page build: scripts/assemble.sh builds the fixture review dir with the real
# assets, scripts/check-page.sh passes it, the budgets that need no browser hold, and every planted
# defect makes check-page.sh exit non-zero. No browser is used.
set -euo pipefail

plugin_root="$(cd "$(dirname "$0")/.." && pwd -P)"
skill="$plugin_root/skills/previewing"
fixture="$plugin_root/tests/fixtures/previewing-page"
assemble="$skill/scripts/assemble.sh"
check="$skill/scripts/check-page.sh"
t="$(mktemp -d)"
trap 'rm -rf "$t"' EXIT
fails=0
ok() { printf 'PASS %s\n' "$1"; }
bad() { printf 'FAIL %s\n' "$1"; fails=$((fails + 1)); }
has() { if grep -qF -- "$2" "$3"; then ok "$1"; else bad "$1: missing '$2'"; fi; }

fresh() { rm -rf "$t/$1"; mkdir -p "$t/$1"; cp -R "$fixture/." "$t/$1/"; }
page_py() { python3 -B - "$@"; }

# ---- the fixture page builds and passes
fresh good
if bash "$assemble" "$t/good" > "$t/assemble.out" 2>&1; then ok "assemble.sh builds the fixture"; else bad "assemble.sh builds the fixture: $(cat "$t/assemble.out")"; fi
page="$t/good/review.html"
if bash "$check" "$t/good" > "$t/check.out" 2>&1; then ok "check-page.sh passes the fixture page"; else bad "check-page.sh passes the fixture page"; cat "$t/check.out"; fi
bash "$check" "$page" > /dev/null 2>&1 && ok "check-page.sh takes a page path too" || bad "check-page.sh takes a page path too"
grep -q '^BAD' "$t/check.out" && bad "no BAD line on the fixture" || ok "no BAD line on the fixture"
grep -q '^end: ' "$t/good/_built.md" && bad "assemble.sh leaves end: to open-page.sh" || ok "assemble.sh leaves end: to open-page.sh"
MENTOR_PLAN_OPEN=off bash "$skill/scripts/open-page.sh" "$t/good/review.html" > "$t/open.out" 2>&1
has "open-page.sh honours MENTOR_PLAN_OPEN=off" "not opened (MENTOR_PLAN_OPEN=off)" "$t/open.out"
has "open-page.sh records the build's end time" "end: " "$t/good/_built.md"

# ---- step 3: assets
css="$skill/assets/page.css"
for rule in '[data-d]{outline-offset:-2px}' '[data-d=add]{outline:2px solid var(--new,#b45309)}' \
  '[data-d=del]{outline:2px dashed var(--new,#b45309)}' '[data-d=chg]{outline:3px double var(--new,#b45309)}' \
  'svg.dd [data-d]{outline:0}'; do
  has "page.css holds the mark rule $rule" "$rule" "$css"
done
page_py "$skill/scripts" "$css" > "$t/css.out" <<'PY'
import sys; sys.path.insert(0, sys.argv[1]); import pagekit
bad = pagekit.css_bad(open(sys.argv[2], encoding='utf-8').read())
if bad: print('\n'.join(bad))
PY
[ -s "$t/css.out" ] && bad "page.css rules on marks set no layout: $(cat "$t/css.out")" || ok "page.css rules on marks set no layout"
grep -qE 'pv-newtag|font-style:italic' "$css" && bad "page.css has no tag or italic rule" || ok "page.css has no tag or italic rule"
js_bytes="$(wc -c < "$skill/assets/page.js" | tr -d ' ')"
[ "$js_bytes" -le 4600 ] && ok "page.js is $js_bytes B (≤ 4,600)" || bad "page.js is $js_bytes B (> 4,600)"
grep -q 'data-d' "$skill/assets/page.js" && bad "page.js does nothing for marks" || ok "page.js does nothing for marks"
loaded="$(cat "$skill/SKILL.md" "$skill/references/page-contract.md" "$skill/references/surface-mockup-contract.md" | wc -c | tr -d ' ')"
[ "$loaded" -le 80000 ] && ok "always-loaded skill text is $loaded B (≤ 80,000)" || bad "always-loaded skill text is $loaded B (> 80,000)"

# ---- steps 4 and 5: page shape, diagrams, strip, To review
page_py "$page" "$skill/scripts" > "$t/shape.out" <<'PY'
import re, sys
sys.path.insert(0, sys.argv[2]); import pagekit as k
root = k.parse(open(sys.argv[1], encoding='utf-8').read())
main = next(n for n in k.walk(root) if n.tag == 'main')
first = next(n for n in main.kids if not isinstance(n, str))
rows = [n for n in k.walk(first) if n.tag == 'tr']
print('first', first.attrs.get('id'), 'rows', len(rows))
for sec in ('sec-seq', 'sec-data'):
    svg = next(n for n in k.walk(k.by_id(root, sec)) if n.tag == 'svg')
    print(sec, ' '.join(s for s in k.STATES if any(g.tag == 'g' and g.attrs.get('data-d') == s for g in k.walk(svg))))
rev = k.by_id(root, 'sec-review')
lis = [n for n in k.walk(rev) if n.tag == 'li' and k.inside(n, lambda p: 'pv-tr' in p.cls())]
print('review', ' '.join(sorted(n.attrs.get('data-row') or n.attrs.get('data-q') for n in lis)))
print('review-max-words', max(len(k.text_of(n).split()) for n in lis))
log = next(n for n in k.walk(rev) if n.tag == 'details')
print('log-open', 'open' in log.attrs)
print('log-summary', ' '.join(k.text_of(next(c for c in log.kids if not isinstance(c, str) and c.tag == 'summary')).split()))
print('log-groups', ' | '.join(' '.join(k.text_of(h).split()) for h in k.walk(log) if h.tag == 'h3'))
print('strip', ' | '.join(' '.join(k.text_of(td).split()) for td in k.walk(first) if 'n' in td.cls()))
PY
has "the first section in main is the change strip with three rows" "first sec-changes rows 3" "$t/shape.out"
has "the sequence diagram holds g[data-d] for every state" "sec-seq add del chg" "$t/shape.out"
has "the ER diagram holds g[data-d] for every state" "sec-data add del chg" "$t/shape.out"
grep -qxF "review 2 4 Q1" "$t/shape.out" && ok "To review shows exactly the open question and the review?: needed rows" || bad "To review shows exactly the open question and the review?: needed rows: $(grep ^review "$t/shape.out")"
has "the full decision log is closed" "log-open False" "$t/shape.out"
has "the closed log counts the plan's 5 rows, not the table separator" "log-summary Full decision log · 5 rows by use case" "$t/shape.out"
grep -q '^log-groups.*Unassigned' "$t/shape.out" && bad "the closed log has no Unassigned group: $(grep ^log-groups "$t/shape.out")" || ok "the closed log has no Unassigned group"
w="$(sed -n 's/^review-max-words //p' "$t/shape.out")"
[ "${w:-99}" -le 25 ] && ok "every To review item is at most 25 words ($w)" || bad "every To review item is at most 25 words ($w)"
has "the strip counts the marks per layer" "strip +4 −2 Δ3 | +3 −3 Δ2 | +15 −3 Δ4" "$t/shape.out"
n="$(grep -o 'data-d=&quot;' "$page" | wc -l | tr -d ' ')"
[ "$n" -ge 3 ] && ok "marks inside srcdoc frames are written escaped ($n)" || bad "marks inside srcdoc frames are written escaped ($n)"
grep -qE 'pg-meta|pg-lede|data-parent|Edge case of' "$page" && bad "no title dl, section lede or edge-card subtitle" || ok "no title dl, section lede or edge-card subtitle"

# ---- planted defects: check-page.sh must exit non-zero, naming the defect
plant() {  # $1 label, $2 expected BAD text, $3 "asis" when review.html itself holds the defect
  [ "${3:-}" = asis ] || bash "$assemble" "$t/p" > /dev/null 2>&1 || true
  if bash "$check" "$t/p" > "$t/p.out" 2>&1; then bad "planted $1: check-page.sh exited 0"
  elif grep -qF -- "$2" "$t/p.out"; then ok "planted $1 is caught"
  else bad "planted $1: no '$2' line"; cat "$t/p.out"; fi
}
scn="_parts/20-scenarios"

fresh p; sed -i.bak 's|>Approve</button>|>Approve</button><span class="mk-tag">NEW · §A4</span>|' "$t/p/$scn/s01-h1.html"
plant '"NEW · §A4" in a payload' 'BAD  change text in a mockup'

fresh p; sed -i.bak -e 's|<button class="mk-btn" data-d="add"|<span data-d="add"><button class="mk-btn"|' -e 's|>Approve</button>|>Approve</button></span>|' "$t/p/$scn/s01-h1.html"
plant 'single-child wrapper mark' 'BAD  wrapper mark'

fresh p; printf '<style>#sec-ui [data-d]{padding:4px}</style>\n' >> "$t/p/$scn/001-style-screen-w1.html"
plant 'layout property on [data-d]' 'BAD  mark CSS sets layout'

fresh p; printf '<style>#sec-ui [ data-d ]{padding:4px}</style>\n' >> "$t/p/$scn/001-style-screen-w1.html"
plant 'layout property on a spaced [ data-d ] selector' 'BAD  mark CSS sets layout'

fresh p; sed -i.bak 's| data-d="add"||' "$t/p/$scn/s01a-h1.html"
plant 'After with no mark' 'BAD  After cell with no mark'

fresh p; sed -i.bak 's|<li>+ Approve button</li>||' "$t/p/$scn/s01-h1.html"
plant 'glyph list that misses a mark' 'BAD  glyph list does not match'

fresh p; sed -i.bak -e 's|data-d="add" tabindex="-1" aria-disabled="true">Export|data-d="chg" tabindex="-1" aria-disabled="true">Export|' -e 's|<li>+ Export button</li>|<li>Δ Export button</li>|' "$t/p/$scn/s01a-h1.html"
plant 'Δ in an add-only single cell' 'BAD  single cell holds'

fresh p; long='Add-only hops draw one cell tagged for both views, because Before is the After minus its outlines, which saves a frame on every hop that only gains elements and keeps the pair for any removal'
sed -i.bak "s/| Add-only hops draw one cell |/| $long |/" "$t/p/_plan.md"
bash "$assemble" "$t/p" > /dev/null 2>&1 || true
page_py "$t/p/review.html" "$skill/scripts" > "$t/long.out" <<'PY'
import sys
sys.path.insert(0, sys.argv[2]); import pagekit as k
root = k.parse(open(sys.argv[1], encoding='utf-8').read())
rev = k.by_id(root, 'sec-review')
li = next(n for n in k.walk(rev) if n.tag == 'li' and n.attrs.get('data-row') == '4')
log = next(n for n in k.walk(rev) if n.tag == 'details')
t = ' '.join(k.text_of(li).split())
print('words', len(t.split()), 'ellipsis', t.endswith('…'), 'full-in-log', 'keeps the pair for any removal' in ' '.join(k.text_of(log).split()))
PY
grep -qxF "words 21 ellipsis True full-in-log True" "$t/long.out" && ok "planted long row: To review cuts it to 20 words with an ellipsis, the closed log keeps it whole" || bad "planted long row: $(cat "$t/long.out")"
bash "$check" "$t/p" > /dev/null 2>&1 && ok "planted long row: the page still passes check-page.sh" || bad "planted long row: the page still passes check-page.sh"

fresh p; sed -i.bak 's| → IF UNNAMED| IF UNNAMED|' "$t/p/_parts/40-seq-1.html"
plant 'diagram Δ with no old → new' 'BAD  changed diagram element without old → new'

fresh p; sed -i.bak 's|^trigger: operator runs imports approve → the status line changes, an approver line is added$|trigger: approver opens a pending import → Approve replaces Skip|' "$t/p/_ids.md"
plant 'note line repeated on a second card (S1b gets S1'\''s trigger)' 'BAD  repeated visible lines'

fresh p; sed -i.bak -e 's|<svg class="dd" |<svg |' -e 's| data-d="[a-z]*"||g' "$t/p/_parts/40-seq-1.html"
plant 'sequence diagram with no delta group and no svg.dd class' 'BAD  diagram with no g[data-d]'

fresh p; perl -0pi -e 's/<g data-d="add"><line/<g><line data-d="add"/' "$t/p/_parts/40-seq-1.html"
plant 'diagram mark on a line instead of its g' 'BAD  diagram mark on a non-g element'

fresh p; bash "$assemble" "$t/p" > /dev/null 2>&1 || true
sed -i.bak 's|<td class="n">+4 −2 Δ3</td>|<td class="n">+5 −2 Δ3</td>|' "$t/p/review.html"
plant 'UI strip count that differs from the marks' 'BAD  strip counts' asis

fresh p; sed -i.bak 's|>Approve</button>|>Approve</button><span data-verbatim>NEW · §A4</span>|' "$t/p/$scn/s01-h1.html"
bash "$assemble" "$t/p" > /dev/null 2>&1 || true
bash "$check" "$t/p" > "$t/p.out" 2>&1 && ok "subject output marked data-verbatim is not change text" || { bad "subject output marked data-verbatim is not change text"; grep BAD "$t/p.out"; }
[ "$fails" -eq 0 ] || { echo "$fails check(s) failed"; exit 1; }
echo "all previewing page checks passed"
