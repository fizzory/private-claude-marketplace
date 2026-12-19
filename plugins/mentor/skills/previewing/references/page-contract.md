# Page contract

The shape of `review.html`, the parts a writer authors, and what `scripts/assemble.sh` and
`scripts/check-page.sh` do with them. The scripts write the scaffold (§1) and inline the page's fixed CSS and
script from `assets/`, so no run reads or retypes them.

**Layout.** One scrolling page that answers "what changes" on three layers, in this order:

```text
review.html
├── title line        subject · plan @ 8 hex · time
├── Changes           first screen: UI · Sequence · Data — counts (+a −r Δc), links, legend
├── UI                use case → scenario card → hop: frame(s) + glyph list (+ ▸ Details, ▸ Comment)
├── Sequence          Architecture-delta when topology moves, then one merged delta diagram per changed flow
├── Data              merged delta ER + glyph table for contracts with no entity
├── To review         open questions · review?: needed rows · ▸ full decision log by use case
└── footer            one line: the layers or sections with no change
```

A layer with no change reads "no change" in the strip and has no section.

## 1. Parts and assembly

| Part | Writer | Holds |
|---|---|---|
| `_parts/20-scenarios/sNN[a]-h<n>.html` | writer, or a cells worker | one hop: its heading and every cell (`surface-mockup-contract.md` §5) |
| `_parts/20-scenarios/001-style-<group>-w<n>.html` | writer, or a cells worker | one `<style>` of chrome CSS scoped under `#sec-ui` |
| `_parts/30-architecture.html` | writer, or the diagrams worker | one `<figure class="pv-dd" id="arch">` with an Architecture-delta diagram; only when topology moves |
| `_parts/40-seq-<k>.html` | writer, or the diagrams worker | one `<figure class="pv-dd" id="seq-<k>">` with flow `seq-<k>`'s merged delta diagram |
| `_parts/50-data.html` | writer, or the diagrams worker | the merged delta ER figure(s), then the glyph table |
| everything else | `assemble.sh` | head with `page.css`, sidebar, strip, title line, use-case headings, card shells, To review, footer with `page.js` |

```bash
bash "$scripts/assemble.sh" "$review_dir"    # reads _ids.md, _plan.md and _parts/; writes review.html
```

It orders cards by use case, then by their order in `_ids.md`, and each card's hops by its hop lines. It exits
1 naming any part `_ids.md` calls for that is missing, and it records the page's size and hash in
`_built.md` (`open-page.sh` records `end:`). It deletes nothing: the writer deletes the parts of anything retired in `_ids.md` before assembling ([revisions.md](revisions.md) → "Regenerate only what changed" step 3), because it draws `30-architecture.html`, `50-data.html` and every style file that exists. A page built by an older
contract is rebuilt whole; its ids are kept.

## 2. Fragment rules and the counting rule

- **Scoped CSS.** A part's `<style>` selects only under its own section: `#sec-ui` for chrome, the diagram's
  own id prefix for a diagram. The one exception is the project's built framework CSS, which stays unscoped
  and is inlined once, in one style file.
- **Prose wraps at phone width.** Text around the mockups never sets `white-space:nowrap` outside a scroll
  box; a long code block or diagram scrolls inside its own `overflow-x:auto` box.
- **Scripts.** Hop files, style files and diagram parts hold no `<script>`, except a pinned framework script
  inside an `iframe srcdoc` and the Mermaid fallback's one module script (§3). Switching never depends on a
  script.
- **Ids.** Every id is unique on the page. Diagram ids carry a per-diagram prefix (`arch-`, `seq-<k>-`, `er-`),
  including `<title>`, `<desc>`, `<marker>`, `<clipPath>` and gradient ids. Anchors are `sec-<name>`
  (`changes`, `ui`, `seq`, `data`, `review`), `uc-<U>`, `scn-<scenario>`, `scn-<scenario>-h<n>` and `seq-<k>`.
- **Radio names** are per card (`S4a-variant`, `S4a-view`, `S4a-width`).
- **Reserved classes** (`.pv-scn`, `.pv-ax`, `.pv-hop`, `.pv-hop-h`, `.pv-v`, `.pv-cap`, every `.pg-*`) are
  selected only by `page.css`.
- **Marks set no layout.** A rule on `[data-d]`, `[data-pv]` or `[data-gap]` sets only `outline`,
  `outline-offset`, `background`, `color` or `text-decoration`, so a mark can never move a box. These are the
  one page rules allowed to reach inside `.pv-payload`. The proof to rerun when these rules change: `rationale.md` → "Measuring a payload box".
- **Diagram deltas** are `<g data-d="add|del|chg">` groups (`SKILL.md` §2); `svg.dd [data-d]{outline:0}`
  keeps the page outline off them.

**The counting rule** (the strip's numbers, recomputed by `check-page.sh`): marks inside each layer section
only.

- UI: `+` and `Δ` from cells whose `data-view` holds `after` (After cells and single cells), `−` from cells
  whose `data-view` holds `before`, each from the first variant only. Δ is drawn in both frames and counted
  once, from After.
- Sequence: every `[data-d]` inside `#sec-seq`, the Architecture-delta included.
- Data: every `[data-d]` inside `#sec-data`, the glyph-table cells included.
- The legend swatches in `#sec-changes` never count.

## 3. Head, title line and sidebar

`assemble.sh` writes these from `_ids.md` and the plan copy.

- **Meta.** `mentor-subject` holds the slug; `mentor-plan-sha256` holds the stamp (`SKILL.md` §7), or `none`
  for a non-plan subject.
- **Title line.** `<h1>` with the subject title, then "· plan @ <first 8 hex> · <time>" (a non-plan subject:
  "· as of <time>"). A legacy `superseded` plan adds `superseded: <child plans>` to the `_ids.md` header, and the
  title line names them.
- **Sidebar**, always in view: Changes · UI (card count) → use case → scenario · Sequence · Data · To review (item count), only
  the sections the page has. The link for the part on screen is marked; at phone width the sidebar folds into
  a top bar that names it.
- **Change strip** (`#sec-changes`, first in `<main>`): one row per layer, UI · Sequence · Data, each with its
  counts `+a −r Δc` and links (use cases; flows; diagrams and contract rows), or "no change". A non-plan page
  reads "as is" instead of counts. One legend line lists only the states in use, as swatches; a second lists
  the provenance marks in use.
- **CDN pins.** Only the project's own CSS framework and icon set, at an exact version, loaded as `<script>`
  from the `cdn:` line in `_ids.md` (a published Artifact blocks CDN stylesheets other than Google Fonts). A runtime that needs the project's own
  configuration gets it in the style file, copied from the repo. Prefer the repo's built CSS inlined in one
  style file, because a JS CSS runtime leaves screens unstyled when scripts are blocked. diagram-design's
  Google Fonts link is added when `_ids.md` names that renderer.
- **Mermaid** (only for a diagram that failed its check twice, `SKILL.md` §2) loads in that diagram's part as
  one module script, `import mermaid from "https://cdn.jsdelivr.net/npm/mermaid@11.4.1/dist/mermaid.esm.min.mjs"`
  inside a try/catch, and the diagram is one `<pre class="mermaid">` captioned "drawn with Mermaid".
- **Theme.** Dark is the default whatever the reader's system setting. Light comes only from the theme
  button, stored per browser. Print always uses the light tokens. Both themes meet the contrast rule in
  `surface-mockup-contract.md` §8.

## 4. Switching CSS

One fixed rule block at the end of `assets/page.css` serves every page. Only a card's variants, its
Before/After view and its width switch; cards and hops always stack. Writers write no switching CSS and no JS.
A build never regenerates it; to change the caps or axes, see `rationale.md` → **Why switching is CSS-only**.

- **Caps.** Variants 1–12 per card; `SKILL.md` §1 **Caps** bounds hops and frames.
- **Positions and ids.** A variant radio's `data-i` is a render-time position; Copy and drafts read only
  `data-id`.
- **Without `:has()`** every variant and view stacks under the card's one `.pv-cap` title; no cell has a caption of its
  own. Print shows everything.
- **In-mockup controls.** An advance control inside a frame that leads to the next hop is an
  `<a href="#scn-<scenario>-h<n>">`; one that changes the variant is a `<label for>` that variant's radio. A
  frame inside `<iframe srcdoc>` has no advance control, because neither reaches out of the frame.

## 5. Cards

`assemble.sh` writes each card from `_ids.md`: an `<article class="pv-scn" id="scn-<id>">` with a sticky title
bar (id chip, title, switches), the `trigger:` line with a chip for each flow that lists the card under
`also=`, a path list on a card with two or more hops or a stub, the hop files in order, and a comment box
folded to one line.

- **Switches.** The view switch appears when a card draws both a Before and an After cell, its labels carrying
  the counts (`After +1 Δ1 · Before −1 Δ1`), so a reviewer knows a flip is worth it; a card with no switch, its cells all single, shows the same counts
  beside its title. The variant switch appears with `variants:`,
  the width switch when a frame carries `pv-reflow`.
- **Comment box.** `<details class="pv-comment">` with a one-line summary, "Comment on <id>"; it opens by
  itself when a draft exists. It holds Copy; Copy all comments sits in the sidebar.
- **Edge cards** are peers: the same shell, a stub link "same as S4 up to h1" when `same-as-parent:` is set.

## 6. To review

`assemble.sh` writes `#sec-review` from `_ids.md` and the plan copy: an `ol.pv-tr` with every open question
(`<li data-q="Q1">`) from `## Questions`, then every decision-log row whose `review?` is `needed`
(`<li data-row="26">`, its decision cut to 20 words and an ellipsis). Then the full decision log, closed, in one
`<details class="pv-log">`, grouped by use case (one table per `use case` value in `## Use cases` order,
`general` last), columns # · decision · why · evidence · result · review? (the last two share a cell, `decided · needed`;
`kept` means settled with you, `decided` means decided by an agent). A legacy plan with no `## Decision log`
shows only its questions; `SKILL.md` §6 starts the log with the first answer. Nothing else is listed: a row the
reviewer need not act on stays in the closed log, one click away. A subject with no plan and no open question
has no To review section.

## 7. Footer, Copy and drafts

- **Footer.** One line naming what is not on the page: "No change: Data · no topology change", or for a
  non-plan subject "Not shown for this subject: …".
- **Copy block.** `[mentor:preview] subject=<slug> scenario=<id> "<title>" [variant=<id>] view=<v>` on the first
  line, the comment below. `variant=` appears only on a card with variants. There is no `hop=`: every hop of a
  card is on screen at once, so the comment names the hop it means.
- **Drafts.** One `localStorage` key per card, `mentor-preview:<subject-slug>:<scenario-id>`, every access in
  try/catch. The slug keeps subjects apart on one origin, and append-only ids keep a draft attached across
  rebuilds. The page works fully when storage is unavailable.
- **Clipboard fallback.** When the clipboard is blocked (a sandboxed Artifact frame), the text appears selected
  in a read-only textarea.

## 8. Checks

```bash
bash "$scripts/check-page.sh" "$review_dir"   # one OK or BAD line per check; exit 1 on any BAD
```

It prints BAD and exits non-zero on any of these:

- change text inside a payload: the old tag text "NEW · §", a circled digit, the old tag class, "plan leaves open:",
  "not traced:"
  (escaped `srcdoc` bodies included; an element carrying `data-verbatim` is exempt);
- a marked element that is a single-child wrapper, or a `data-gap` stand-in with content;
- a CSS rule or inline style on `[data-d]`, `[data-pv]` or `[data-gap]` that sets a property other than
  `outline`, `outline-offset`, `background`, `color` or `text-decoration`, in the page or in any `srcdoc` (a
  `data-gap` stand-in's own inline style may also set its size: `width`, `height`, `min-width`, `min-height`,
  `display`, `vertical-align`);
- an After cell holding a figure with no `[data-d]`, on a plan page;
- a `before after` single cell holding a − or Δ mark;
- a glyph list whose items do not match its cell's marks, state by state;
- a diagram on a plan page (an `svg.dd`, any `svg` in Sequence or Data, or another `svg` outside UI holding a
  mark) with no `g[data-d]` group, or with a `data-d` on an element other than `<g>`;
- a changed diagram group (`g[data-d="chg"]`) whose text has no `→`, outside the Architecture-delta;
- a missing or malformed strip, or strip counts that differ from the counting rule;
- a visible note line, at least 30 characters long, whose first 60 characters appear twice (the default view
  and first variant only, outside mockups, diagrams, closed folds and the sidebar);
- a To review item that is neither an open question nor a `review?: needed` row, or one of those missing;
- and the integrity checks: doctype, closing `</html>`, unique ids, every `href="#…"` resolves, both assets
  inlined, no script in a hop or diagram.

A page over 1 MB prints one WARN line; report it to the user with the heaviest parts (`wc -c` over `_parts/`). Nothing is cut to fit
(`surface-mockup-contract.md` §8 → **Whole screens from the real components**).

## 9. Publishing constraints

The page is written so it can be published as an Artifact without changes:

- external scripts only from `cdn.jsdelivr.net/npm/` (or another host the publishing tool allows) at an exact
  version; stylesheets only from Google Fonts; everything else inline;
- colours as tokens on `:root` (dark), redefined for the light theme under `[data-theme="light"]`, and an
  explicit `body` background;
- no horizontal page scroll at phone width: the contents fold into a top bar, frames scroll inside
  `.pv-stage`, and page prose wraps long names;
- pictures from `shots/` by relative path, passed to the publishing tool as supporting files;
- host chrome stays schematic (`surface-mockup-contract.md` §6).
