#!/usr/bin/env bash
# Check a retrospective PR/MR body, or with --issue a mentor issue draft, before any
# remote write. No state mutations.
#   retro-pr-body-check.sh [--forbid <term>]... <body-file>
#   retro-pr-body-check.sh --issue --title <title> [--forbid <term>]... <body-file>
set -euo pipefail
usage='body-file: provide one readable Markdown file'
mode=pr; file=""; has_title=0; title=""; forbid=()
while [ "$#" -gt 0 ]; do
  case "$1" in
    --issue) mode=issue; shift ;;
    --title)
      [ "$#" -ge 2 ] || { echo '--title: provide the issue title' >&2; exit 1; }
      has_title=1; title="$2"; shift 2 ;;
    --forbid)
      { [ "$#" -ge 2 ] && [ -n "$2" ]; } || { echo '--forbid: provide a non-empty term' >&2; exit 1; }
      forbid+=("$2"); shift 2 ;;
    -?*) echo "option: unknown $1" >&2; exit 1 ;;
    *)
      [ -z "$file" ] || { echo "$usage" >&2; exit 1; }
      file="$1"; shift ;;
  esac
done
if [ -z "$file" ] || [ ! -f "$file" ]; then
  echo "$usage" >&2
  exit 1
fi
if [ "$mode" = pr ] && [ "$has_title" = 1 ]; then
  echo '--title: only with --issue' >&2
  exit 1
fi
if [ "$mode" = issue ] && [ "$has_title" = 0 ]; then
  echo '--issue: --title is required, because the title is public too' >&2
  exit 1
fi
# ${forbid[@]+...} keeps an empty array safe under set -u on bash 3.2.
python3 - "$mode" "$file" "$title" ${forbid[@]+"${forbid[@]}"} <<'PY'
import ipaddress
import re
import sys
from pathlib import Path

mode, title = sys.argv[1], sys.argv[3]
forbid = sys.argv[4:]
try:
    body = Path(sys.argv[2]).read_text(encoding="utf-8")
except (OSError, UnicodeError):
    print("body-file: cannot read UTF-8 Markdown")
    sys.exit(1)

errors = []


def check_pr(body):
    if "<!--" in body:
        errors.append("html comment: not allowed in a retro PR body")
    opens = list(re.finditer(r"<details\b[^>]*>", body, re.I))
    closes = list(re.finditer(r"</details\s*>", body, re.I))
    exact_open = re.search(r"^<details><summary>Review notes</summary>$", body, re.M)
    exact_close = re.search(r"^</details>$", body, re.M)
    visible = body
    if re.search(r"`{3,}|~{3,}", body):
        errors.append("fences: code fences are not allowed anywhere in the body")
    if len(opens) > 1 or len(closes) > 1:
        errors.append("details: at most one collapsed block is allowed")
    if len(opens) != len(closes) or (opens and closes and opens[0].end() > closes[0].start()):
        errors.append("details: opening and closing tags must form one complete block")
    valid_details = (
        len(opens) == len(closes) == 1
        and exact_open is not None and exact_close is not None
        and opens[0].start() == exact_open.start()
        and closes[0].span() == exact_close.span()
        and exact_open.end() <= exact_close.start()
    )
    if (opens or closes) and not valid_details:
        errors.append("details: use exact lines <details><summary>Review notes</summary> and </details>")
    if valid_details:
        visible = body[:exact_open.start()] + body[exact_close.end():]
        tail = body[exact_close.end():].strip()
        if tail and not re.fullmatch(r"(?:🤖\s*)?(?:Generated|Created) (?:with|by) [^\n]+", tail, re.I):
            errors.append("details: only the host attribution line may follow the collapsed block")

    allowed = ["Needs your call", "Changes", "Not in this PR"]
    headings = list(re.finditer(r"^[ \t]*(#{1,6})[ \t]+(.+?)[ \t]*#*[ \t]*$", visible, re.M))
    names = [match.group(2) for match in headings]
    if "Changes" not in names:
        errors.append("sections: ## Changes is required")
    if any(match.group(1) != "##" or match.group(2) not in allowed for match in headings):
        errors.append("sections: only Needs your call, Changes, Not in this PR are allowed")
    if len(names) != len(set(names)) or [allowed.index(n) for n in names if n in allowed] != sorted(allowed.index(n) for n in names if n in allowed):
        errors.append("sections: visible sections must appear once in the prescribed order")
    if opens and any(match.start() > opens[0].start() for match in headings):
        errors.append("details: the collapsed block must follow all visible sections")

    opening = visible[:headings[0].start()].strip() if headings else visible.strip()
    sentence_ends = re.findall(r"[.!?][\"'”’)]*(?=\s|$)", opening)
    if (not opening or "\n\n" in opening or len(sentence_ends) != 1
            or not re.search(r"[.!?][\"'”’)]*$", opening)):
        errors.append("opening: use one sentence before the first ## heading")
    if len(opening.split()) > 25:
        errors.append("opening: at most 25 words")

    sections = {}
    for index, heading in enumerate(headings):
        end = headings[index + 1].start() if index + 1 < len(headings) else len(visible)
        sections[heading.group(2)] = visible[heading.end():end]


    def list_items(section, label):
        items = []
        for line in section.splitlines():
            if not line.strip():
                continue
            if re.match(r"^\s*(?:[-+*]|\d+[.)])\s+", line):
                items.append(line.strip())
            elif items:
                items[-1] += " " + line.strip()
            else:
                errors.append(f"{label}: use list items")
        if len(items) > 5:
            errors.append(f"{label}: at most 5 items")
        return items


    for index, item in enumerate(list_items(sections.get("Needs your call", ""), "needs your call"), 1):
        parts = re.fullmatch(r"- \[ \] Confirm: (.+?)\s+—\s+(.+?)\.\s+Otherwise:\s+(.+?)\.", item)
        if not parts or any(not part.strip() for part in parts.groups()):
            errors.append(f"needs your call: item {index} must use - [ ] Confirm: <pick> — <why>. Otherwise: <alternative>.")
            continue
        for label, part, cap in zip(("pick", "why", "alternative"), parts.groups(), (15, 15, 10)):
            if len(part.split()) > cap:
                errors.append(f"needs your call: item {index} {label} exceeds {cap} words")
    list_items(sections.get("Not in this PR", ""), "not in this PR")


    def table_cells(line):
        line = line.strip()
        if line.startswith("|"):
            line = line[1:]
        if line.endswith("|") and not line.endswith("\\|"):
            line = line[:-1]
        return [cell.strip() for cell in re.split(r"(?<!\\)\|", line)]


    if "Changes" in sections:
        lines = sections["Changes"].strip().splitlines()
        header = ["#", "Agent now…", "Because in the session…", "Where"]
        if (len(lines) < 2 or table_cells(lines[0]) != header
                or len(table_cells(lines[1])) != 4
                or not all(re.fullmatch(r":?-{3,}:?", cell) for cell in table_cells(lines[1]))):
            errors.append("changes: use the template table header and separator")
        else:
            rows = []
            for line in lines[2:]:
                if not line.strip() or "|" not in line:
                    break
                rows.append(table_cells(line))
            if not rows:
                errors.append("changes: table needs at least one data row")
            for index, cells in enumerate(rows, 1):
                if len(cells) != 4:
                    errors.append(f"changes: row {index} must have four cells")
                    continue
                if len(cells[1].split()) > 15:
                    errors.append(f"changes: row {index} Agent now exceeds 15 words")
                if len(cells[2].split()) > 25:
                    errors.append(f"changes: row {index} Because in the session exceeds 25 words")
                if not re.fullmatch(r"`[^`\s|]+`\s+\((?:new|edit|trigger)\)", cells[3]):
                    errors.append(f"changes: row {index} Where must hold one path and state (new, edit or trigger)")

    banned = r"\b(?:lens|epoch|synthesizer|node|manifest|overlay|Accepted|Rejected|Backlog|Leftover)\b"
    if re.search(banned, visible, re.I):
        errors.append("visible words: remove internal workflow terms")
    if ".mentor/" in visible:
        errors.append("visible paths: .mentor/ belongs only inside details")


ISSUE_HEADER = re.compile(
    r"Mentor \S+ on (?:Claude Code|Codex) · [^·\n]+ · mentor parts used: [^·\n]+"
    r" · session coverage: (?:full|partial)")
DRAFTED = "Drafted by a mentor retro, filed with the user's approval."
COMMON = ["Kind", "What the user wanted", "What happened", "What mentor says today",
          "Why it is not a one-off"]
ISSUE_FIELDS = {
    False: COMMON + ["Why this home", "Proposed wording", "Done when"],
    True: COMMON + ["Why prose cannot do it", "Smallest mechanism (suggestion)",
                    "Until then", "Done when"],
}
KIND = re.compile(r"principle|capability gap|(?:playbook|new playbook|skill): [a-z0-9][a-z0-9-]*")
TODAY = re.compile(r"`[^`\n]+` → .+ — (?:missing|did not fire|followed and wrong)")
BACKING = re.compile(r"backing: (?:[1-3] of 3 reviewers|a mentor rule failed)\.?$")


def check_issue(body, title):
    """A mentor issue: header lines, then ## <n>. entries of - **Label:** fields."""
    if "<!--" in body:
        errors.append("html comment: not allowed in a mentor issue")
    if re.search(r"`{3,}|~{3,}", body):
        errors.append("fences: code fences are not allowed anywhere in the body")
    if re.search(r"</?details\b", body, re.I):
        errors.append("details: a mentor issue has no collapsed block")
    if (not re.fullmatch(r"retro: .+ — .+", title) or len(title) > 80
            or title.rstrip().endswith(".")):
        errors.append("title: use retro: <kind> — <what mentor should do>, at most 80 characters, no trailing period")
    headings = list(re.finditer(r"^[ \t]*(#{1,6})[ \t]+(.+?)[ \t]*#*[ \t]*$", body, re.M))
    opening = [line.strip() for line in (body[:headings[0].start()] if headings else body).splitlines()
               if line.strip()]
    if len(opening) != 2 or not ISSUE_HEADER.fullmatch(opening[0]) or opening[1] != DRAFTED:
        errors.append("opening: use the Mentor <version> on <host> header line, then the Drafted by a mentor retro line")
    if not headings:
        errors.append("sections: at least one ## 1. <what mentor should do> entry is required")
    for index, heading in enumerate(headings, 1):
        number = re.fullmatch(r"(\d+)\. (.+)", heading.group(2))
        if heading.group(1) != "##" or not number:
            errors.append("sections: only ## <n>. <what mentor should do> entries are allowed")
            continue
        if int(number.group(1)) != index:
            errors.append(f"sections: number the entries 1, 2, 3 in order (entry {index})")
        if len(number.group(2).split()) > 15:
            errors.append(f"entry {index}: heading exceeds 15 words")
        end = headings[index].start() if index < len(headings) else len(body)
        fields, quoted = [], {}
        for line in body[heading.end():end].splitlines():
            field = re.match(r"^- \*\*(.+?):\*\*[ \t]*(.*)$", line)
            if field:
                fields.append([field.group(1), field.group(2).strip()])
            elif not line.strip():
                continue
            elif fields and re.match(r"^[ \t]+\S", line):
                quote = re.match(r"^[ \t]+> ?(.*)$", line)
                if quote:
                    quoted[len(fields) - 1] = True
                fields[-1][1] = (fields[-1][1] + " " + (quote.group(1) if quote else line.strip())).strip()
            else:
                errors.append(f"entry {index}: use - **Label:** value list items")
        values = dict(fields)
        kind = values.get("Kind", "")
        if not KIND.fullmatch(kind):
            errors.append(f"entry {index}: Kind must be principle, playbook: <name>, new playbook: <name>, skill: <name> or capability gap")
        expected = ISSUE_FIELDS[kind == "capability gap"]
        labels = [label for label, _ in fields]
        for label in expected:
            if label not in labels:
                errors.append(f"entry {index}: missing {label}")
        for label in labels:
            if label not in expected or labels.count(label) > 1:
                errors.append(f"entry {index}: unexpected {label}")
        if sorted(labels) == sorted(expected) and labels != expected:
            errors.append(f"entry {index}: fields must follow the template order")
        for position, (label, value) in enumerate(fields):
            if not value:
                errors.append(f"entry {index}: {label} is empty")
            cap = 250 if label == "Proposed wording" else 60
            if len(value.split()) > cap:
                errors.append(f"entry {index}: {label} exceeds {cap} words")
            if label == "Proposed wording" and not quoted.get(position):
                errors.append(f"entry {index}: Proposed wording must be a blockquote under its label")
        if "What mentor says today" in values and not TODAY.fullmatch(values["What mentor says today"]):
            errors.append(f"entry {index}: What mentor says today must be `<path>` → <heading>: \"<quote>\" — missing, did not fire, or followed and wrong")
        if "Why it is not a one-off" in values and not BACKING.search(values["Why it is not a one-off"]):
            errors.append(f"entry {index}: Why it is not a one-off must end with backing: <n> of 3 reviewers, or a mentor rule failed")
        if "Done when" in values and " → " not in values["Done when"]:
            errors.append(f"entry {index}: Done when must read <situation or prompt> → <observable behaviour>")
    # Quoted mentor text may use mentor's own words; everything the retro wrote may not.
    own = "\n".join(line for line in body.splitlines()
                    if not re.match(r"^[ \t]*>|^- \*\*What mentor says today:\*\*", line))
    own += "\n" + title
    if re.search(r"\b(?:epoch|Accepted|Rejected|Leftovers?)\b", own, re.I):
        errors.append("visible words: remove retro run words (epoch, Accepted, Rejected, Leftover)")
    if ".mentor/" in own:
        errors.append("visible paths: .mentor/ paths stay out of a mentor issue")


def redact(body):
    # Redaction applies to the entire uploaded body, including collapsed review notes.
    if re.search(r"[\w.+-]+@[\w.-]+\.[A-Za-z]{2,}\b", body):
        errors.append("redaction: email address found")
    if re.search(r"(?<![A-Za-z0-9])(?:gh[pousr]_|glpat-|sk-|xox[abp]-|AKIA[0-9A-Z]{16}|-----BEGIN)", body):
        errors.append("redaction: token or key shape found")
    if re.search(r"/(?:Users|home)/[^/\s`<>]+", body):
        errors.append("redaction: replace named home paths with ~/")
    # Consume whole decimal octets; punctuation may follow, but another dotted octet may not.
    ipv4 = re.findall(r"(?<![\w.])(?:[0-9]{1,3}\.){3}[0-9]{1,3}(?!\w|\.+[0-9])", body)
    has_ip = any(all(int(octet) <= 255 for octet in candidate.split(".")) for candidate in ipv4)
    ipv6 = re.findall(r"(?<![\w:])(?:[\da-fA-F]{0,4}:){2,}[\w:.]*(?![\w:])", body)
    for candidate in ipv6:
        # Validate before trimming: a trailing colon may complete a compressed address.
        # Try shorter colon-group prefixes for word suffixes; validation keeps MACs out.
        while "::" in candidate or candidate.count(":") >= 3:
            try:
                ipaddress.IPv6Address(candidate)
            except ValueError:
                if candidate[-1] in ":.,;)":
                    candidate = candidate[:-1]
                else:
                    candidate = candidate[:candidate.rfind(":") + 1]
            else:
                has_ip = True
                break
        if has_ip:
            break
    if has_ip:
        errors.append("redaction: IP address found")


if mode == "issue":
    check_issue(body, title)
else:
    check_pr(body)
public = body + "\n" + title
# Inline code and link targets are not prose; issue references in plain text are.
prose = re.sub(r"`+[^`\n]*`+", "", public)
prose = re.sub(r"\]\([^\n)]*\)", "]", prose)
if re.search(r"[#!]\d+\b", prose):
    errors.append("references: write change numbers in words, without # or !")
if re.search(r"^\s*(?:[-*]\s+)?(?:\*\*)?None(?:\*\*)?\.?\s*$", body, re.M | re.I):
    errors.append("placeholders: omit empty sections instead of writing None")

redact(public)
for term in forbid:
    words = term.split()
    # The whole term, any case; each word of a multi-word name too, as written.
    checks = [(term.strip(), re.I)] + ([(w, 0) for w in words if len(w) >= 2] if len(words) > 1 else [])
    for word, flags in checks:
        if re.search(r"(?<![A-Za-z0-9])" + re.escape(word) + r"(?![A-Za-z0-9])", public, flags):
            errors.append(f'forbid: "{word}" appears; paraphrase it away')

for error in dict.fromkeys(errors):
    print(error)
sys.exit(bool(errors))
PY
