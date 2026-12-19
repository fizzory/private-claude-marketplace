# Diagrams (§2)

Read this reference only when the section plan includes **Sequence** or **Data**.

## Renderer and profile resolution

The renderer and profile are saved once per repo in `.mentor/config.json`
(`diagram_renderer`, `diagram_profile`), so no build asks twice:

```bash
cfg="$state_dir/config.json"
renderer="$(jq -r '.diagram_renderer // empty' "$cfg" 2>/dev/null)"; profile="$(jq -r '.diagram_profile // empty' "$cfg" 2>/dev/null)"
save_cfg() {   # $1 = key, $2 = value; keeps every other key and the file's mode
  [ -f "$cfg" ] || printf '{}\n' > "$cfg"
  tmp="$(mktemp)" && jq --arg k "$1" --arg v "$2" '.[$k] = $v' "$cfg" > "$tmp" && cat "$tmp" > "$cfg"
  rm -f "$tmp"
}
```

- **Both set:** use the saved profile and ask nothing; whoever draws the diagrams (the
  writer on the small path, the diagrams worker on the large one) loads `diagram-design`
  when `renderer` is `diagram-design`. A saved profile that plainly belongs to another
  project (its name or brand) counts as unset.
- **Unset:** load the `diagram-design` skill. If it loads, ask its profile question once,
  if it has one, then `save_cfg diagram_renderer diagram-design` and
  `save_cfg diagram_profile <name>`. If it does not load,
  `save_cfg diagram_renderer fallback` and, for a plan subject, append a decision-log row
  (`decided`, `review?: optional`) saying the page used hand-drawn diagrams because
  diagram-design was not installed, naming its source,
  `https://github.com/cathrynlavery/diagram-design` (on Claude Code: `/plugin marketplace
  add cathrynlavery/diagram-design`, then `/plugin install diagram-design@diagram-design`),
  then `record-write` as §6 does. Installing a plugin is the user's call.
- **`diagram-design` saved but it cannot load this session:** use the fallback and say so
  in the report.

## Fallback

Hand-drawn inline SVG that follows diagram-design's rules: its tokens, per-diagram id
prefixes, no overlapping boxes, text inside its box, everything inside the viewBox. A
diagram that fails that check after one fix is drawn in Mermaid (`page-contract.md` §3)
and captioned `"drawn with Mermaid"`. `diagram-design` and the fallback never share a page.

## Mentor's delta brief

`diagram-design` has no added, removed or changed state for a sequence or an ER, so every
diagram on a plan page follows this convention on top of its type's rules:

| State | Glyph | Diagram |
|---|---|---|
| added | `+` | stroke 2, `ink`; a filled `ink` chip with a `paper` glyph |
| removed | `−` | stroke 0.8, `muted`, label struck through; a dashed hollow chip; a removed item keeps its slot as a ghost |
| changed | `Δ` | label `old → new`, the old part struck in `muted`; a hollow `ink` chip |
| unchanged | — | as the type draws it; a run of 2 or more becomes one `⋮ n UNCHANGED` row |

- **Groups:** each delta element (message, lifeline, entity, field, relation) is one
  `<g data-d="add|del|chg">` holding its line, chip and label, so `check-page.sh` counts
  changes the same way on all three layers. A container (lifeline, entity, file) is marked
  only when it is itself added or removed (one group, children unmarked), or when its own
  name, type or cardinality changes (`Δ`, `old → new`). A change inside it is marked on
  the child alone, so a header never stands for its rows and nothing counts twice;
  `check-page.sh` fails a `Δ` group with no `→`.
- **Glyph and shape carry the state;** colour never does it alone. The accent stays on the
  1–2 headline elements (diagram-design's focal rule) and never marks a delta state.
- **Legend:** each delta diagram keeps its own bottom legend strip listing the states it
  uses, as diagram-design requires; the chips there are plain shapes, not `data-d` groups.
  An ER with no `Δ` group drops the `Δ` swatch.
- **Sequence:** every sequence diagram lives in the Sequence section, one merged diagram
  per changed flow on the After's lifelines and order; keep one unchanged message on each
  side of a change and elide the rest, which keeps it inside the type's 12-message budget.
  Draw a Before/After pair only when lifeline order itself changes. A flow that is one
  participant's decision path with many exits is drawn as a flowchart.
- **Data:** one merged ER (db-schema when types and constraints are the point); an
  unchanged entity shows its key row and `⋮ n unchanged`. Contracts with no entity (files,
  checks, attributes, scripts) go in a glyph table (`table.pv-gt`),
  `glyph | name | was | now`, code literals only, each glyph cell carrying its `data-d`.
- **Architecture** is drawn only when boxes or edges move, with diagram-design's
  Architecture-delta type and the same groups; otherwise the footer reads `"no topology
  change"`.

## Composition

Each diagram is inlined as `<svg class="dd">` inside its part's `<figure class="pv-dd">`
(`page-contract.md` §1), with ids prefixed `arch-`, `seq-<k>-` or `er-` and the profile's
CSS in the part's own `<style>`. Run diagram-design's own checks on a standalone copy when
they are installed.
