---
name: previewing
description: |
  One scenario-based HTML review page for any subject: a mentor plan, a design doc, a subsystem or the code
  as it is today (no plan needed), or the thing under discussion. It mocks up every surface the change
  reaches (web, mobile, CLI, chat, API, email, push, or a new one), with each edge case as its own card,
  plus sequence and data diagrams (merged deltas for a plan). Each scenario card has a comment box with Copy, to comment per scenario
  and paste back in chat. Writes a local .mentor/reviews/[subject-slug]/review.html and opens it
  (published only on a yes). Use for /mentor:preview, "preview this plan",
  "show me X as an HTML page", "render X as a local page", "make a diagram page for X", "a diagram of the
  current X flow", "from the end user's or QA's point of view", "mock up the screens and edge cases", "I
  want to see this instead of reading markdown", "refresh the preview". Distinct from grilling (a
  question-by-question stress test of a plan, no page).
---

# Preview — one review page on three layers

## Host portability

Use a structured question UI when the host offers one; otherwise ask the same focused question directly and wait for the answer. If delegated agents are unavailable or prohibited, perform the required research, review, or implementation serially and retain the same evidence, scope, and verification contract. Treat Mentor helpers as optional host integrations: resolve them with `PLUGIN_ROOT` first, then `CLAUDE_PLUGIN_ROOT`; if neither is available, work from the repository's durable `.mentor/` artifacts and report any state action that cannot be performed safely. This rule overrides later host-specific tool names, preserving user choice and plan continuity across hosts.

Build **one HTML page per subject** that shows what changes on three layers, so a person reviews by looking
instead of reading prose: the **UI** (every surface an actor receives, with a mark on each changed element),
the **sequence** (one merged delta diagram per changed flow) and the **data** (one merged delta ER, plus a
glyph table for contracts with no entity). A change strip on the first screen counts each layer's changes.
The subject stays the source of truth: the page is regenerated from it, never edited into it.

**Every preview ask re-enters this contract**: the first one, a "refresh the preview", a mid-revision
regeneration. Run §0–§5 (or §7 for a revision) each time. Why each rule is here is in
`references/rationale.md`; read it before overriding one.

## When to use

- `/mentor:preview`, or a request to see a plan, a subsystem or a doc rendered as a page with mockups or
  diagrams.
- `planning` Step 5 delegates here when the user opts into a review page.
- A mentor plan that already has a page changed (§7).

## When NOT to use

- The user wants to **stress-test a written plan**: that is `grilling`, a conversation, not a page.
- Nobody asked for a page. A review page is opt-in, never a default deliverable.
- The plan itself needs writing or revising: that is `planning`. This skill draws what exists.

## Workspace

```text
.mentor/reviews/<subject-slug>/      # gate-exempt, like plans/
├── review.html     # the assembled page
├── _ids.md         # use cases, surfaces, flows, questions, cards, hops, variants, base: — append-only ids
├── _plan.md        # copy of the plan the page was built from (plan subjects; §1, §7)
├── _brief.md       # distilled source pack: research findings, or a subject with no file
├── _built.md       # start: and end: of the build, then one line per part (open-page.sh writes end:)
├── shots/          # real captured pictures, only where pixels matter
└── _parts/         # the authored parts (references/page-contract.md §1)
```

## §0 — State dir, subject and slug

```bash
plugin_root="${PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT}}"
# Neither set (some headless shells): this skill's own base directory, two levels up.
[ -f "$plugin_root/hooks/plan-state.sh" ] || plugin_root="$(cd "<this skill's base directory>/../.." 2>/dev/null && pwd)"
if [ -n "$plugin_root" ] && [ -f "$plugin_root/hooks/plan-state.sh" ]; then
  state_dir="$(bash "$plugin_root/hooks/plan-state.sh" dir)"
else
  state_dir="$(git rev-parse --show-toplevel 2>/dev/null || pwd)/.mentor"
fi
scripts="<this skill's base directory>/scripts"; [ -f "$scripts/assemble.sh" ] || echo "scripts missing: $scripts"
command -v python3 >/dev/null || echo "python3 missing: assemble.sh and check-page.sh need it"
ls -t "$state_dir"/plans/*/plan.md 2>/dev/null | head -3   # candidate plan subjects, newest first
if [ -n "$plugin_root" ] && [ -f "$plugin_root/hooks/plan-state.sh" ]; then
  sibling_wts="$(bash "$plugin_root/hooks/plan-state.sh" gate --verbose | sed -n 's/^elsewhere=\([^ ]*\).*/\1/p')"
  [ -n "$sibling_wts" ] && bash "$plugin_root/hooks/plan-state.sh" list --owners
fi
```

**Resolve the subject**, in priority order:

1. the **argument**: free text, a file or dir path, or a plan-slug substring;
2. the **newest plan** above, when the conversation is about it. When `$sibling_wts` is non-empty, first drop
   every candidate whose OWNER matches one of those worktrees, because a sibling's live marker means that plan
   is mid-write. If that leaves nothing or an ambiguous pick, ask for the subject. Name the plan you picked;
3. the feature or system under discussion in the **current conversation**.

Derive a kebab-case `<subject-slug>` that stays the same across runs. **When the subject is a mentor plan, the
slug is the plan's dir name**, so the plan's page is found without guessing. Then:

```bash
review_dir="$state_dir/reviews/<subject-slug>"
mkdir -p "$review_dir/_parts/20-scenarios"
printf 'start: %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" > "$review_dir/_built.md.new" && { grep -v '^start: ' "$review_dir/_built.md" 2>/dev/null >> "$review_dir/_built.md.new"; mv "$review_dir/_built.md.new" "$review_dir/_built.md"; }
case "$state_dir" in */.mentor)   # in a repo: keep review pages out of commits, as the hooks do
  [ -f "$plugin_root/hooks/lib/state.sh" ] && . "$plugin_root/hooks/lib/state.sh" && mentor_ensure_gitignore "$state_dir" ;;
esac
```

Test helpers with `-f`, never `-x`: the file is not always executable, and an `-x` test silently skips every
helper call. Replace `<this skill's base directory>` with the folder this `SKILL.md` was loaded from, or the state dir, the
sibling check and the gitignore helper silently fall back. `_built.md`'s `start:` and `end:` time every build,
look and open included, so the next change can show a saving. `.mentor/` is exempt from the plan edit gate, so
previewing is legal while a gate is armed.

## §1 — Source pack, section plan and inventory

| Subject kind | Source pack |
|---|---|
| A document (a mentor plan, spec, ADR, README) | its path, read directly |
| Repo code or a subsystem | the real file paths; when the area is broad, a read-only survey writes FINDINGS with `file:line` EVIDENCE to `_brief.md` |
| No file (the conversation, facts gathered live) | the main thread distills it into `_brief.md` |

Open every brief with the plan-level Goal: line verbatim; for a missing line or plan, follow planning's
[Role resolution](../planning/SKILL.md#decision-maker) fallback rule, so every piece of work stays tied to the
requested outcome. Every brief carries **invent nothing**: every claim, string, colour and step traces to the
source pack or the plan. **Research is read-only**: files and git, never a command against a running service,
container or database (contract §1). What the code cannot settle becomes an open question.

**Catch-up first.** When `review.html` exists for a plan subject, compare its stamp with the plan (§7) and
treat a mismatch as a revision. When `_ids.md` exists but `review.html` does not, a build stopped: keep the pinned ids, and if `_plan.md` no longer matches the plan, run §7 steps 1–2 first. A small build rewrites every part whose last `_built.md` line is missing or whose hash differs, then assembles; a large build resumes per `references/large-builds.md` → "Resume".

**Section plan.** A layer appears only when the subject changes it, and the strip and footer name the ones
left out, so silence never reads as "forgotten". For a non-plan subject read "changes" as "explains what the
user asked to see"; cells are `view=current` and carry no marks.

| Section | Included when the subject… | Holds |
|---|---|---|
| UI | has a scenario with a changed hop (a plan), or any in-scope scenario (a non-plan subject) | use case → scenario card → hop, changed hops only |
| Sequence | changes an interaction between two or more participants, or moves topology | one merged delta per changed flow; an Architecture-delta only when boxes or edges move |
| Data | changes a schema, contract, permission, error or config key | a merged delta ER; a glyph table for contracts with no entity |
| To review | is a plan, or raised open questions | open questions and `review?: needed` rows; the full log closed |

**Inventory.** Walk each scenario from trigger to outcome and record it in `_ids.md` (contract §4): use cases
(derived from the plan, never asked), one `trigger:` line per scenario, hops with their surfaces, variants,
flows, `base:`, and every open question under `## Questions`. When the plan (or a non-plan subject's source pack) names each hop's
surface and code chain, read contract §3–§4 and skip §1–§2 and `surface-catalog.md` §2; otherwise the large
path's trace worker traces per contract §1–§2 (`references/large-builds.md`). Then copy the plan to `_plan.md`.

- **The code's chain wins.** When the plan's link contradicts an emitter's guard, draw the code's chain and
  turn the plan's link into an open question.
- **A new surface** no family matches is settled with contract §2's five questions; ask at most one question
  per new surface, before drawing, and record a SURFACE BRIEF that later runs reuse.
- **Ids are append-only.** On a re-run, read `_ids.md` first; never renumber or reuse an id or an edge-card
  letter, because comment drafts are keyed by them.
- **Before and After** follow contract §7, with `base:` recorded once per repo.
- **Caps.** A card holds at most 6 hops, 12 variants and 40 frames, and a parent at most 8 edge cards; split
  before pinning ids.
- **Read big files by heading.** `bash "$scripts/md-slice.sh" index <file>`, then `section <file> '<ERE>'` or
  `rows <file> 3 5-7`, instead of reloading `plan.md` or `_ids.md` whole after a compaction
  (why: `references/rationale.md` → "Main-thread reads by heading, and twelve cells workers per wave").

**Pick the path.** Count frames from `_ids.md` (sum over hops of variants × views; a single cell is one frame).
Under 30 frames, with the plan (or a non-plan subject's source pack) naming every surface and chain, take the
**small path**: the main thread writes
every part itself, with no trace, cells or diagrams worker and no recount of its own work, because agent
count, not frame count, dominates build time. Otherwise follow `references/large-builds.md`, then return to §4.

**What the small path reads** (and nothing else): this file; `references/page-contract.md`;
`references/surface-mockup-contract.md` → §3–§8; `references/surface-catalog.md` → the §1 headings of the
primitives the page draws, and §3. diagram-design's own skill text is read only to draw diagrams (§2). That is 68,396 B of
previewing text plus about 1.1–2.0 KB per primitive drawn.

## §2 — Diagrams

Only when the section plan includes Sequence or Data.

**The renderer and profile are saved once per repo** in `.mentor/config.json` (`diagram_renderer`,
`diagram_profile`), so no build asks twice:

```bash
cfg="$state_dir/config.json"
renderer="$(jq -r '.diagram_renderer // empty' "$cfg" 2>/dev/null)"; profile="$(jq -r '.diagram_profile // empty' "$cfg" 2>/dev/null)"
save_cfg() {   # $1 = key, $2 = value; keeps every other key and the file's mode
  [ -f "$cfg" ] || printf '{}\n' > "$cfg"
  tmp="$(mktemp)" && jq --arg k "$1" --arg v "$2" '.[$k] = $v' "$cfg" > "$tmp" && cat "$tmp" > "$cfg"
  rm -f "$tmp"
}
```

- **Both set:** use the saved profile and ask nothing; whoever draws the diagrams (the writer on the small path, the diagrams worker on the large one) loads `diagram-design` when `renderer` is `diagram-design`. A saved profile that plainly belongs to another project (its name or brand) counts as unset.
- **Unset:** load the `diagram-design` skill. If it loads, ask its profile question once, if it has one, then
  `save_cfg diagram_renderer diagram-design` and `save_cfg diagram_profile <name>`. If it does not load,
  `save_cfg diagram_renderer fallback` and, for a plan subject, append a decision-log row (`decided`,
  `review?: optional`) saying the page used hand-drawn diagrams because diagram-design was not installed,
  naming its source, `https://github.com/cathrynlavery/diagram-design` (on Claude Code: `/plugin marketplace
  add cathrynlavery/diagram-design`, then `/plugin install diagram-design@diagram-design`), then `record-write`
  as §6 does. Installing a plugin is the user's call.
- **`diagram-design` saved but it cannot load this session:** use the fallback and say so in the report.

**Fallback.** Hand-drawn inline SVG that follows diagram-design's rules: its tokens, per-diagram id prefixes,
no overlapping boxes, text inside its box, everything inside the viewBox. A diagram that fails that check after
one fix is drawn in Mermaid (`page-contract.md` §3) and captioned "drawn with Mermaid". diagram-design and the
fallback never share a page.

**Mentor's delta brief.** diagram-design has no added, removed or changed state for a sequence or an ER, so
every diagram on a plan page follows this convention on top of its type's rules:

| State | Glyph | Diagram |
|---|---|---|
| added | `+` | stroke 2, `ink`; a filled `ink` chip with a `paper` glyph |
| removed | `−` | stroke 0.8, `muted`, label struck through; a dashed hollow chip; a removed item keeps its slot as a ghost |
| changed | `Δ` | label `old → new`, the old part struck in `muted`; a hollow `ink` chip |
| unchanged | — | as the type draws it; a run of 2 or more becomes one `⋮ n UNCHANGED` row |

- **Groups.** Each delta element (message, lifeline, entity, field, relation) is one
  `<g data-d="add|del|chg">` holding its line, chip and label, so `check-page.sh` counts changes the same way
  on all three layers. A container (lifeline, entity, file) is marked only when it is itself added or removed
  (one group, children unmarked), or when its own name, type or cardinality changes (`Δ`, `old → new`). A
  change inside it is marked on the child alone, so a header never stands for its rows and nothing counts
  twice; `check-page.sh` fails a `Δ` group with no `→`.
- **Glyph and shape carry the state**; colour never does it alone. The accent stays on the 1–2 headline
  elements (diagram-design's focal rule) and never marks a delta state.
- **Legend.** Each delta diagram keeps its own bottom legend strip listing the states it uses, as
  diagram-design requires; the chips there are plain shapes, not `data-d` groups. An ER with no `Δ` group drops the `Δ` swatch.
- **Sequence:** every sequence diagram lives in the Sequence section, one merged diagram per changed flow on the After's lifelines and order; keep one unchanged
  message on each side of a change and elide the rest, which keeps it inside the type's 12-message budget. Draw
  a Before/After pair only when lifeline order itself changes. A flow that is one participant's decision path
  with many exits is drawn as a flowchart.
- **Data:** one merged ER (db-schema when types and constraints are the point); an unchanged entity shows its
  key row and `⋮ n unchanged`. Contracts with no entity (files, checks, attributes, scripts) go in a glyph
  table (`table.pv-gt`), `glyph | name | was | now`, code literals only, each glyph cell carrying its `data-d`.
- **Architecture** is drawn only when boxes or edges move, with diagram-design's Architecture-delta type and
  the same groups; otherwise the footer reads "no topology change".

**Composition.** Each diagram is inlined as `<svg class="dd">` inside its part's `<figure class="pv-dd">`
(`page-contract.md` §1), with ids prefixed `arch-`, `seq-<k>-` or `er-` and the profile's CSS in the part's own
`<style>`. Run diagram-design's own checks on a standalone copy when they are installed.

## §3 — Draw

Write the parts `page-contract.md` §1 lists, one Write each, reading the plan and `_ids.md` by heading:

1. **Hop files** per `surface-mockup-contract.md` §5–§6: each changed element carries one `data-d`, each cell
   one glyph list, an add-only hop one cell. One style file holds the chrome CSS.
2. **Diagram parts** per §2: `40-seq-<k>.html` per flow, `30-architecture.html` only when topology moves,
   `50-data.html` with the ER and the glyph table.
3. Record each written part in `_built.md` as `<path under _parts> sha=<first 12 hex of its sha256>`.

The writer never types the head, sidebar, strip, shells, To review or footer: `assemble.sh` writes them, which
is most of a page's fragments and none of its judgment.

## §4 — Assemble and check

1. **Record** what was written (§3). A worker-built part is recounted first (`references/large-builds.md`).
2. **Self-explanation audit**, only when the page mocks up a UI surface, the plan's goal or constraints ask
   for a minimal-copy or self-explanatory UI, or any of `interface-design`'s principles, and the plan is not
   yet approved (a §7 regeneration after approval skips it; software-change's Run rules audit the built UI
   then): dispatch one agent that runs `Skill(skill="mentor:interface-design")` in audit mode on the hop
   files and returns findings only, so no mockup HTML enters the main thread (serially, when delegation is
   unavailable). A low-text design tends to move meaning into hover, and catching that on the mockup costs
   nothing. Each finding that needs a product call becomes an open question in `_ids.md` (a finding one of
   the skill's five principles or its accessibility guards already settles is not a product call); every
   other finding becomes a decision-log row in the plan (§6's columns, `review?: needed`, then `record-write`
   as §6 does) and a fresh `_plan.md` copy. The mockup is not redrawn for these findings. It is not part of
   the small path's build.
3. **Route open items.** Every detail the plan leaves open, trace contradiction or audit question is one line
   under `## Questions` in `_ids.md`; untraced details stay in their hop's Details fold.
4. **Assemble:** `bash "$scripts/assemble.sh" "$review_dir"`. It exits 1 naming any missing part.
5. **Check:** `bash "$scripts/check-page.sh" "$review_dir"`. Fix every BAD in the part it names and assemble
   again; a BAD is never waived. Report a WARN over 1 MB with the heaviest parts; screens stay whole
   (contract §8).
6. **Look once** when the host has a browser tool (its own pane or a headless browser; never the user's
   browser, which only §5 opens): one load at 1280×800 (DevTools `Emulation.setDeviceMetricsOverride`; a headless
   `--window-size=1280,800` gives a 713 px viewport) to confirm the strip sits on the first
   screen, then a resize to 375 px to confirm `document.documentElement.scrollWidth` equals `innerWidth`. Serve the folder with
   `python3 -m http.server --bind 127.0.0.1 --directory "$review_dir" 8765` if the tool cannot open a local
   file, and stop it afterwards. Static checks cannot see white-on-white text or an unstyled frame.

## §5 — Deliver

Open the page only with the script, never with `open`, a browser binary or `xdg-open` directly: its
`MENTOR_PLAN_OPEN=off` switch is how headless runs and tests stay out of the user's browser.

```bash
bash "$scripts/open-page.sh" "$review_dir/review.html"
```

Report the path, the strip's three rows, the card count, the renderer, the build time from `_built.md`, any
size warning, and whether it opened (the script prints `not opened (MENTOR_PLAN_OPEN=off)` when switched off).
On a revision, say the page was updated rather than opening it again.

**Then offer publishing once per build**, when the host has a tool that publishes a private page (an Artifact
on Claude): publish only on yes, passing `shots/` as supporting files. Without such a tool, the page stays local
and you say so. A run that found the page current and rebuilt nothing makes no offer.

## §6 — The two answer channels

**Open questions, in chat, one per turn.** After a run that built or revised the page, take the items under
`## Questions` in dependency order and ask one at a time, putting the cleanest practical option first, marked
Recommended. Write each question so it stands alone: plain words, no plan section numbers or ids the user would have to look up. When
the subject is a mentor plan, append each verdict to the plan's `## Decision log` as a new row (planning Step
4's columns: `# · use case · decision · why · evidence · result · review?`, with `result: kept`). Immediately
after this plan write, run `bash "$plugin_root/hooks/plan-state.sh" record-write <plan-slug>` when the helper
resolved in §0, so mentor's own writes do not read as drift. Move the answered question to `retired:` and
regenerate (§7). A legacy plan with no `## Decision log` gets one, with those seven columns, holding its first
recorded answer. Only a genuine product or preference call becomes one of these questions; anything evidence or
a decision-maker agent can settle (planning Step 3) is settled and logged instead. This loop never depends
on `grilling`.

**A run that changed nothing asks nothing.** When the catch-up check finds the page current and nothing is
rebuilt, say how many questions are still open and that the user can say "go through them" when ready.
Re-asking the same question every time someone opens the page turns a review into a nag.

**Scenario comments.** Each card's comment box and Copy produce a block like:

```text
[mentor:preview] subject=fastship-release-gate scenario=S4a "QA bypass: release not ready" view=after
<comment>
```

When the user pastes one, treat it as review input on that card: answer it, revise the plan (then §7), or fix
the page. Every hop is on screen at once, so the comment itself says which hop it means.

## §7 — Re-preview on revision, and keeping the plan and page in sync

A page that lags its plan has reviewers commenting on behaviour that is no longer planned, so a plan and its
page change **together**.

**When this runs** (plan subjects that have a `review.html`):

- any turn that changed `plan.md` content, whoever changed it: this skill's §6 loop, `planning`, or a plain
  edit in chat (on Claude, mentor's plan-open hook reminds you after a Write or Edit of the plan);
- the catch-up check at the start of every `previewing` run.

Step progress marks (`✅` ticks) and `.state.json` are not plan changes. Run it **once per turn, after the
last plan edit**, not after each edit.

**The stamp:**

```bash
plan="$state_dir/plans/<slug>/plan.md"
plan_sha="$(sed 's/ *✅//g' "$plan" | { sha256sum 2>/dev/null || shasum -a 256; } | cut -d' ' -f1)"
page_sha="$(sed -n 's/.*name="mentor-plan-sha256" content="\([0-9a-f]*\)".*/\1/p' "$review_dir/review.html" | head -1)"
[ "$plan_sha" = "$page_sha" ] && echo "page current" || echo "page stale"
```

The stamp drops `✅` marks, so ticking a step never makes a page stale.
`assemble.sh` writes it into `<meta name="mentor-plan-sha256">` and the title line from `_plan.md`.

**Regenerate only what changed:**

1. `diff <(sed 's/ *✅//g' "$review_dir/_plan.md") <(sed 's/ *✅//g' "$plan")` shows the changed plan text;
   with no `_plan.md`, treat every section as changed.
2. Map changed plan sections to parts through `_ids.md`: each card's `plan:` list, the `## Sections` lines and
   each flow's line under `## Flows` (`grep -n` the changed section names, then `md-slice.sh section` the cards
   it hits). Re-run the §1 inventory for affected scenarios: append new cards, hops, variants, flows and
   questions, move vanished ones to `retired:`, and keep every existing id.
3. Rewrite those hop files and diagram parts (§3) and delete the parts of anything retired. A changed decision
   log or question list needs no part: `assemble.sh` rebuilds To review.
4. When a revision replaces a term, grep the rewritten parts for the old term and account for each hit.
5. Copy the plan to `_plan.md`, assemble and check (§4).

## Done when

- `review.html` exists under `.mentor/reviews/<subject-slug>/` and `check-page.sh` printed no BAD line; a page
  over 1 MB is reported with the size warning, not cut.
- Its layers match the section plan, and the strip and footer name every layer left out.
- `_built.md` holds the build's `start:` and `end:`.
- It was opened (or `MENTOR_PLAN_OPEN=off` was reported), and, when the run built or revised it, publishing was
  offered if the host can publish.
- Every open question was asked one per turn, or there were none, or the run changed nothing (§6); for a
  mentor plan, each answer is a decision row in the plan.
- For a plan subject, the page's `mentor-plan-sha256` equals the current plan's hash.
- When §4 step 2 applied, the self-explanation audit ran on the mockup before the approval question, and each
  finding was asked or logged.

### Do NOT

- Do **not** write outside `.mentor/reviews/<subject-slug>/` except the three writes this skill names:
  `.mentor/.gitignore` through `mentor_ensure_gitignore` (§0), the `diagram_renderer` and `diagram_profile`
  keys in `.mentor/config.json` (§2), and a decision-log row (or a first `## Decision log` table) in a mentor
  plan (§2, §4 step 2, §6). Never the repo source.
- Do **not** edit the subject beyond that decision row.
- Do **not** mark a change in a mockup with text, a glyph, a wrapper or a number: one `data-d` is the mark
  (contract §6).
- Do **not** type the scaffold or the page assets, or retype the checks: the scripts own them.
- Do **not** draw a plan's link as today's behaviour when the code's chain says otherwise.
- Do **not** run a command against a running service, container or database during research (§1).
- Do **not** put a `<script>` or switching CSS in a hop file or diagram part, or embed a picture as base64.
- Do **not** open the page with anything but `open-page.sh` (§5).
- Do **not** renumber or reuse a use case, card, edge-card letter, hop, flow, question or variant id.
- Do **not** publish without the user's yes, or ask more than one question per turn.
