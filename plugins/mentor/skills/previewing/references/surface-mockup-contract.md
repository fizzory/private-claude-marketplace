# Surface mockup contract

The rules for drawing **whatever a person or program receives** in a scenario: a screen, CLI output, a chat
post, an assistant's tool call, an API body, an email, a push, a printed file, or a surface nobody listed.
On the small path the writer reads §3–§8; a plan that does not name every hop's surface and chain takes the
large path, where a trace worker applies §1–§4 (`SKILL.md` §1); every cells worker reads the whole contract, plus its
own primitives in `surface-catalog.md` (`references/large-builds.md`).

Every cells-worker brief carries the literal token `mentor:frontend-mockup`. The token names this contract,
and it covers every surface, not only web screens.

Contents: 1 Inventory · 2 Resolution · 3 Edge cards and variants · 4 `_ids.md` · 5 Hop files and cells ·
6 Change marks and provenance · 7 Before/After and the change predicate · 8 Faithfulness, format and
accessibility

## 1. Inventory

The inventory runs after the section plan and before any drawing, because the ids, the hops each card owns
and the frame count that picks the path all come from it.

**Tracing is read-only.** Read files and git history (`grep`, `git show`, `git log`); never run a command
against a running service, container or database to see how the change would behave, not even inside a
rolled-back transaction. The user's running stack is theirs, and the page draws what the code and the plan
say. A behaviour the code cannot settle becomes an open question (`## Questions` in `_ids.md`). A screenshot
of a screen the running app already shows, for §8's Before picture, is allowed: it reads what is there.

Walk each scenario from its trigger to its outcome and list every surface someone perceives. A scenario is an
actor, a trigger, an outcome and an ordered chain of **hops**.

- **A hop starts** where the perceiver changes, or moves to a different app, route, channel or conversation,
  file or device (CLI → chat → web; the command's channel → the channel the bot posts in).
- **Nesting.** Without that move, an overlay that hides the view (a modal, sheet, dialog or permission prompt,
  a TUI keystroke step) is a frame of the hop. An output added to the view (a toast, an ephemeral reply, an
  inline tool call) nests in the frame of the step that produced it.
- **CI output.** A CI job log is a hop only when the plan changes what the job prints. Tool output also posted
  elsewhere is drawn once, where the actor reads it.
- **Order and caps.** Hops run in causal order; in a fan-out each branch records `after=h<n>`. A card holds at
  most 6 hops, 12 variants and 40 frames, and a parent holds at most 8 edge cards; split before ids are pinned.
  On a re-run a card that a revision pushes past a cap keeps every id, and the overflow starts a new parent
  scenario `S<next>` whose title names the card it continues.

| # | Signal, strongest first | Example |
|---|---|---|
| 1 | The plan states the surface | "posts to the deploy topic", "returns 403", "prints" |
| 2 | The plan names a changed path | `cmd/<tool>/seal.go`, `*.proto`, `templates/email/*.html`, `app/**/page.tsx` |
| 3 | An emitter reached from a changed symbol | grep the symbol, then each status value, event, queue or routing key and column it writes, then the consumers that switch on them, link by link until the outcome. Where the chain leaves the repo (a CI job, a third party), the next link is the code that writes the status back |
| 4 | A dependency or config key | `web-push`, `react-toastify`, `@slack/bolt`, a webhook URL key |
| 5 | Wording alone | "notify", "tell the user" |

**Check every hop against its emitter's guard, whichever signal found it.**

- Read the guard around the emit call (the `case` or `if` on status, stage, flag or role) and every value that
  delivers to it. Record them on the hop line as `guard=` and `via=`. The parent card's hop line lists
  **every** value the trigger reaches, including the ones its edge cards draw; each edge card's `takes:` picks
  one of them.
- **Find every writer of each value.** A status is often written in one app and switched on in another, so
  grep the value's constant across every app in the repo. Each writer the trigger reaches is its own `via=`
  link, recorded as `status:X (file:symbol, async)`. A value whose writer is not found stays its own link,
  marked untraced (§6), and is never folded into another value.
- A guard value the trigger reaches off the main path is an **edge card**. A value the trigger cannot reach
  belongs to another scenario.
- **The code's chain wins.** When the plan places a hop after a trigger its guard rules out, draw the code's
  chain, mark the plan's link as left open (§6), and add an open question. Never draw the plan's link as
  today's behaviour.
- A hop found only in code records `found=code`. It becomes a question only when its guard or payload reads
  something the plan changes; otherwise it is unchanged context (§7).
- The inventory locates only a `file:symbol` per hop, so no HTML or CSS body reaches the main thread.

## 2. Resolution

**Family, then primitive.** The `surface-catalog.md` §2 Detection column gives the family and its default
primitive, but **the payload the code emits decides**: a chat post sent as `{text}` with no card payload is a
P3 message, not a P4 card. Prefer what the person sees at the hop; if still tied, use the shape fallback.

**Emit and render are recorded separately.**

- `emit=` is the call site that writes the bytes, with their stream and exit or status code. One string
  written from two call sites gives a second card: an edge card when the stream or code differs, otherwise a
  variant.
- `render=` is the code that draws the bytes, or `platform:<name> · dialect:<markup>` when a platform or the
  OS draws them. A dialect with no in-repo spec is marked "(verify)", and its frame carries a `<details>`
  holding the exact bytes sent.

**Shape fallback and the five questions.** When no family matches, pick the primitive by shape
(`surface-catalog.md` §2, Shape fallback), and settle five questions before drawing: (1) who perceives it,
and through which channel; (2) which `file:symbol` produces it; (3) what hosts it, and whether that chrome is
ours; (4) its limits; (5) its outcomes and variants. Derive all five from the repo. Ask at most **one**
question per new surface, only when (1) or (2) is open, cleanest option first.

**SURFACE BRIEF.** A new surface is recorded as `family: new:<slug>` with a compact brief:

```text
SURFACE BRIEF: label-zpl · confidence: high · settled: derived+asked 2026-10-10
PERCEIVER: warehouse picker, printed 4x6 label        PRODUCER: services/shipping/label.go:RenderZPL
HOST: thermal label printer · chrome ours: no          LIMITS: 4x6 in, 203 dpi, 48 chars per line
OUTCOMES: ok · edge: missing-address (ErrNoAddress) · variant: long-name (cut at 48)    SHAPE: paged → P9
```

A re-run reuses the brief verbatim and asks nothing; it is re-derived only when the plan text it cites changes
or the user corrects it. `confidence: low` adds a frame label and an open question. Written without
delegation, it records `settled: self-authored`.

## 3. Edge cards and variants

- **An edge case is its own scenario card**: any outcome other than the parent's main path (an error, an
  empty result, a timeout, a denied permission, a guard that is false, a failure status). A different stream,
  exit code, HTTP or RPC status, or status value is an edge card too, because whoever receives it acts on it
  differently.
- **Each `via=` value is its own card.** Two values that reach a hop through different links are two cards,
  even when the consumer handles them in one branch and their posts look alike.
- **Same outcome, different message: one card with Differences lines.** When several cases take the same
  value and end the same way and differ only in what they print, keep one card. Its frame draws the main
  case once; each other case is one line in the cell's glyph list with no glyph, `case → the line that differs`, starting with a word (`with --dry-run → …`, never `--dry-run → …`), so the reviewer reads only what differs and `check-page.sh` does not read a leading `+`, `-`, `−` or `Δ` as a mark.
- **Ids.** The parent id plus a lowercase letter (`S1a`, `S1b`, …), append-only (§4 **Stability**), so
  drafts never orphan. Each
  edge card has its own comment box, Copy and draft key.
- **Body.** An edge card repeats only the hops that differ from its parent, keeping the parent's hop ids.
  The hops identical to the parent's are one stub link in its path ("same as S1 up to h2",
  `same-as-parent: h2` in `_ids.md`). A hop the edge card's path never reaches is not drawn: the card's path ends at its outcome.
- **Variants never change the outcome.** They change presentation only: a platform, a theme, images
  blocked, a long value, which of several equivalent tools sent the same bytes. A platform the plan cares
  about is a variant `platform` (`ios`, `android`), never a second scenario. A card with no variants draws
  no variant switcher.
- **One operation, several entry points: a `channel` variant.** One handler reached through REST, gRPC, an
  MCP tool or a CLI command is one hop with a `channel` variant per entry point, not one hop each: hops are a
  causal chain, these are alternatives. An entry point whose outcome differs is an edge card.
- **Overlays** (a modal, sheet, dialog, permission prompt) are frames of their hop, not variants.

## 4. `_ids.md` schema

Written once the inventory is done and read first on every re-run. Order: header, use cases, surfaces,
sections, flows, questions, scenarios (each parent followed by its edge cards). `assemble.sh` builds the
sidebar, the card shells and To review from it, so every line it reads is part of the page.

```markdown
# Preview ids — fastship-release-gate
title: FastShip release gate
base: 4f1c2ab (git merge-base HEAD main)
built-from: plan.md sha256 3e1a9c07… · renderer: diagram-design profile=default
cdn: https://cdn.jsdelivr.net/npm/@tailwindcss/browser@4.1.13
## Use cases
- U1 · "Ship a release" · S4, S4a
## Surfaces
### gchat-deploy
family: chat · primitive: P3 (plain text, no cardsV2) · group: conversation · owner: platform:Google Chat
emit: worker/src/consumers/deployments/tickets/deployment-tickets.consumer.ts:sendGoogleChatNotification (HTTP 200)
render: platform:Google Chat · dialect: Chat text formatting (verify) · chrome: schematic chat client
## Sections
30-architecture: plan §A3, §A8 · 50-data: plan §A4, §A6
## Flows
- seq-1 · "QA bypass: CLI to chat to ticket" · also=S4,S4a · plan §A3
## Questions
- Q1 · Which header emoji does a WAITING post carry? · Recommended: none, as today
## Scenarios
### S4 — QA bypass
use_case: U1 · actor: QA engineer · plan: §A3, §A5
trigger: QA engineer runs thanos deploy --bypass → the ticket moves to queued and chat says so
hops:
- h1 · cli-thanos · trigger · found=plan · view=before+after
- h2 · gchat-deploy · after=h1 · via=status:ENV_VAR_SYNC_FAILED (sync gate, async) | DEPLOYMENT_FAILED (execute job, async) · guard=stage in GAMMA,DELTA · found=code · view=before+after
variants: (none)
### S4a — QA bypass: release not ready
parent: S4 · use_case: U1 · takes: readiness=NOT_READY · plan: §A5 · same-as-parent: h1
trigger: QA engineer bypasses a release that is not ready → the CLI refuses, exit 2
hops:
- h3 · web-ticket · view=after
variants:
- ios "iOS" (platform) · android "Android" (platform)
retired: S4b (2026-10-12) · hop h4 of S4 (2026-10-12)
```

- **Use cases** are derived from the plan, never asked: the plan's own grouping when it has one, otherwise
  actor plus goal. Every scenario names one with `use_case:`; the page groups cards by it.
- **`trigger:`** is the card's one line, "who does → result", in plain words.
- **`## Questions`** holds every open question the build raised (§1, §6, `SKILL.md` §4); To review shows them.
- **`## Flows`** lists every changed flow; `also=` names the cards that link to it with a chip. Each flow is
  drawn once, in the Sequence section.
- **`title:`** and **`cdn:`** are optional: the title defaults to the plan's first heading, and `cdn:` lists the
  pinned framework and icon scripts a screen frame needs (`page-contract.md` §3).

**Stability.** `S<n>`, edge-card letters, `h<n>`, `seq-<k>`, `U<n>` and `Q<n>` are append-only: never
renumbered or reused. Variant ids and surface slugs are stable kebab names, and list order is display order.
A fact on a line may be corrected; an id never changes. A re-run matches hops by surface slug plus `after`,
edge cards by the value they take and variants by id, appends new entries and moves vanished ones to
`retired:` permanently. Copy blocks, draft keys, anchors and id prefixes use stable ids only.

**Picture keys.** A hop that §8 says may need a picture records `pixels=a`, `b` or `c` (the §8 reason), plus
`shot=shots/<file>` when a real capture exists.

## 5. Hop files and cells

One file per hop, `_parts/20-scenarios/sNN[a]-h<n>.html` (`NN` is the parent's two-digit number, an edge card
adds its letter), holding every frame of that hop for every variant and view. `assemble.sh` writes the card
around it.

```html
<div class="pv-hop" id="scn-S4-h2" data-id="h2">
  <h5 class="pv-hop-h"><span class="pv-hop-n">h2</span> Chat · #deploys <span class="pv-via">reached by the sync gate or the execute job</span></h5>
  <div class="pv-v" data-view="before">
    <figure class="pv-p3">
      <div class="pv-chrome">schematic chat client · #deploys</div>
      <div class="pv-payload" data-src="worker/…/deployment-tickets.consumer.ts:sendGoogleChatNotification">…<span data-d="chg">❌ Sync failed</span>…</div>
      <figcaption>Chat post, S4 h2, Before</figcaption>
    </figure>
    <ul class="pv-diffs"><li>Δ Header: ❌ Sync failed → ⏸ Waiting for sync</li></ul>
  </div>
  <div class="pv-v" data-view="after">…the same frame, marked…
    <ul class="pv-diffs"><li>+ Retry link</li><li>Δ Header: ❌ Sync failed → ⏸ Waiting for sync</li></ul>
    <details class="pv-fold"><summary>Details</summary><p>Sources: worker/…/deployment-tickets.consumer.ts:147-158</p></details>
  </div>
</div>
```

- **Every hop is on screen, in path order.** Its `id` is `scn-<scenario>-h<n>`. Its `<h5 class="pv-hop-h">`
  names the hop id, the surface and where it is, plus the `via=` link that reaches it, in plain words with no
  citation.
- **Cells.** Each `.pv-v` carries `data-view` (`before`, `after`, `current`, or `before after` for one cell
  shown in both views) and, only on a card with variants, `data-vr` listing the variant positions it serves.
  Exactly one cell is visible per hop, variant and view. A new hop's Before is a cell with one line, "Not there
  before", and no figure.
- **Add-only hop: one cell.** When a hop that exists today only gains elements (no − and no Δ), draw one cell tagged `data-view="before
  after"`: Before is the After minus its outlines, so a second frame would show nothing new. Any − or Δ keeps
  the pair, with both frames marked. A wholly new hop keeps its "Not there before" Before cell. A Change-set cell (P11) is
  `before after diff`, since its diff shows both views and may hold − and Δ.
- **The glyph list.** Under each figure, one `ul.pv-diffs` names every mark in that cell, one item per mark,
  glyph first: `+` added, `−` removed, `Δ` changed (`Δ Status: Pending → Awaiting approval`). Items are noun
  phrases of at most 8 words, with no citation and no sentence: the outline already points at the element,
  so the list only names it, and it is the text twin for screen readers and print. A Δ item appears in both
  frames' lists, since both frames mark it. Differences lines (§3) follow, with no glyph. The list replaces
  every note: no On screen, What happens or caveat text is written, because the mockup and the Sequence
  section already say it.
- **One closed fold, only for a finding.** `details.pv-fold` holds the `Sources:` line and any finding:
  untraced details (§6), drift from an implemented plan (§7), a limit crossed or a Before contrast failure
  (§8). With none of those, there is no fold.
- **Views inside one frame** (an email's Inbox, Open and Plain-text views, a raw payload, P9's Raw) are stacked
  `<details>`, never radios or tabs.
- **No page controls in a hop file:** no `<script>`, no `<form>`, and no radio or checkbox inputs, which the
  page's switching could confuse. A mockup's own buttons are real `<button type="button">` elements,
  `disabled` where the real control is disabled and otherwise `tabindex="-1" aria-disabled="true"`. Other
  fields are drawn as static elements carrying the project's classes.
- **Ids.** Prefix every id in a hop file `<scenario>-h<n>-<variant>-<view>-` (`s4a-h2-ios-after-mk1`),
  including SVG `<title>`, `<desc>`, `<marker>`, `<clipPath>` and gradient ids, because many cells share one
  page.
- **Reserved classes.** No worker CSS selects `.pv-scn`, `.pv-ax`, `.pv-hop`, `.pv-hop-h`, `.pv-v`, `.pv-cap`
  or any `.pg-*` class; the page's rules own them. Put layout on an element inside the cell. The page puts each
  figure on a dotted backdrop, so a frame needs no outer margin or background of its own.
- **Chrome CSS** goes in one style file, `_parts/20-scenarios/001-style-<group>-w<n>.html`, scoped
  `#sec-ui .pv-<primitive>`. Project-rendered CSS that is not the pinned framework goes in the same file,
  scoped to the payload's root class (`#sec-ui .pv-payload .tour-card`).
- **The frame supplies the host's inherited defaults.** Each frame wrapper sets the text colour, background,
  font and `color-scheme` the real host gives its content, so the review page's theme never leaks into a
  mockup. The project's own dark mode is a `dark` variant applied the project's way, never inherited.
- **One or more payloads per frame**, one `.pv-payload` per thing the receiver gets separately: stdout and
  stderr, a request and its response. Chrome may select a payload element itself but never its descendants.
- **CSS isolation runs both ways.** Chrome rules set every property they rely on and never lean on UA
  defaults, because the project's CDN framework (Tailwind preflight) restyles `pre`, `button`, `ol` and
  headings page-wide. When that is not enough, a frame may use an `<iframe srcdoc>`, with `sandbox=""` unless it must run the pinned
  framework script: escape `&`
  first, then `"`, then `<` as `&lt;`, so no literal tag reaches the hop file. Copy the first four mark rules
  from `page.css`, literal colour included, into the frame's own `<style>`: a page custom property does not
  reach inside a frame, and without the fallback colour the rule draws nothing. Marks inside the frame count
  like any other (`check-page.sh` reads the frame's document).
- **Images.** No external images. An image is a box at its real dimensions or aspect ratio, labelled with its
  real alt text and source (`[image 600x120 · alt "Acme logo" · emails/assets/logo.png]`). Avatars and app
  icons are initials on a neutral shape.
- **Motion.** No typewriter, streaming, slide-in or pulse effect; a mockup is static per frame.
- **Screen readers.** Each `<figure>` has a `<figcaption>` naming the surface, card, hop, variant and view.
  The page hides it visually: the hop heading and the view switch already say it on screen.

## 6. Change marks and provenance

**A change mark is one attribute on the changed element: `data-d="add"`, `"del"` or `"chg"`.** Nothing else
goes into the payload for a change: no wrapper, glyph, tag, number or sentence, because text inside a mockup
changes its box and reads as part of the product. The page draws the mark as an outline (`page.css`): solid
for added, dashed for removed, double for changed. An outline takes no space, so the box never moves. Why: `rationale.md` → "Why three layers…".

- **Where.** Added elements carry `data-d="add"` in the After frame, removed ones `data-d="del"` in the Before
  frame, changed ones `data-d="chg"` in both. Mark the element itself, never a wrapper around a single child (`check-page.sh` fails one).
- **Padding.** A marked element needs at least 3 px of padding, from its own class or the payload's CSS,
  because the outline is drawn 2 px inside the border and covers an unpadded first glyph. Never pad through a
  `[data-d]` rule: that would move the box when marks are stripped.
- **Text surfaces** (terminal, chat text, wire, file): one bare span around the changed line or field,
  `<span data-d="chg">import 42: awaiting approval</span>`, nothing more.
- **Open and untraced details.** The mark goes on the element, or on a sized empty stand-in carrying
  `data-gap="unspecified"` (the plan leaves it open) or `data-gap="untraced"` (no source in the repo); its size
  comes from its own class or inline style. The stand-in stays empty. An open detail becomes an open question in `_ids.md`
  `## Questions`; an untraced one is a finding in the hop's Details fold.
- **Subject output that names these markers.** When the code under review itself prints "NEW · §", a circled
  digit or another string `check-page.sh` treats as change text (a page about previewing), put
  `data-verbatim` on that element so the check reads it as the product's text.

**Provenance** says how sure a drawing is, not what changed. Inside each payload verbatim is the default and
only exceptions carry an attribute, so every exception can be counted.

| Class | Markup | Treatment | Rule |
|---|---|---|---|
| Verbatim from code | default in `.pv-payload`; `data-src="file:symbol"` per element group | unmarked; the fold's `Sources:` line lists each `file:line-range (symbol)` | every tool, command, flag, field, operation and message is found in source, or it is a change or untraced |
| Neutral host chrome | `.pv-chrome` | grey schematic, system font, initials avatars | only the host context needed to read the payload; no vendor logo, colour or font |
| Illustrative | `data-pv="illus" data-kind="model\|sample\|runtime"` | dotted underline plus a screen-reader word (`<span class="pg-sr"> (sample)</span>`) | non-deterministic content: assistant prose, chart values, latencies, timestamps; "sample" only when no fixture exists |
| Untraced · left open | `data-gap="untraced"` · `data-gap="unspecified"` on an empty stand-in | hatched · dashed | a detail with no source in the repo, never guessed · an After detail the plan leaves open |

An explanation the frame needs but the receiver never sees ("the browser shows this on hover") is a
`.pv-chrome` note under the payload. Illustrative text is never italic, because italic changes glyph widths. Host chrome stays schematic because a page that imitates a real
organisation's branding cannot be published.

## 7. Before/After and the change predicate

**Before** is what the code did without the plan's change, for the same input, read at the `base:` that
`_ids.md` records once per repo:

- the change is not in the tree yet: `HEAD`;
- the change is on this branch only: `git merge-base HEAD <default branch>`;
- the change is already merged: the parent of the first commit that implements it, named beside `base:`.

Read files there with `git show <base>:<path>`. A surface that is generated or gitignored has no history; its
Before is a copy the project kept, named as a capture. **After** is the plan; for a plan already implemented,
draw what it specifies and put any later drift in the hop's Details fold, raising it as an open question only when it changes what a
reviewer would decide.

- Each card has **one** Before/After switch, shown when any hop draws both frames; its labels carry the
  counts (`page-contract.md` §5).
- An edge card or variant the plan introduces shows in Before
  what today's code does with that input, labelled "today, same input", or "Not reachable before".
- A non-plan subject draws each cell `data-view="current"`, with no switch and no marks.

| Primitive | Before is taken from | Before reads "not there before" when |
|---|---|---|
| P1 Screen | the route, components, tokens and i18n | the route is new |
| P2 Terminal | a golden file or output the user pasted; otherwise built from print calls and flag definitions, labelled "assembled from source, not captured" | the command is new |
| P3 Conversation | the code that builds each system message; human turns are sample and assistant prose illustrative, on both sides | nothing was posted there before |
| P4 · P5 | the payload builder and its exact JSON · the template and send code (From, subject) with fixtures | the card or template is new |
| P6 Notification | both the payload builder and the renderer (worker plus service worker) | the notification is new |
| P7 Wire exchange | proto, OpenAPI or SDL; the handler's error branch; marshaller config; the transport wrapper, such as an MCP error prefix | the endpoint or operation is new |
| P8 · P9 · P10 | prompts and SSML · template, columns and formats · panel config, with the same data on both sides | the flow, export or panel is new |
| P11 · Spec card | none: the diff is the comparison, shown in both views · the producing code, if it exists at `base:` | the hop is new · the producing code does not exist at `base:` |

**What counts as changed (plan subjects).** A hop has changed when anything its receiver gets differs, in any
variant: text, fields, headers, order, stream, exit or status code, error prefix, a limit crossed, timing or
count (retries, backoff, TTL, rate), or whether it is sent at all. A one-line CLI message, an MCP error prefix
or a chat header is a change. An unchanged hop the path still needs is drawn as its heading and one line,
"unchanged", with no frame: a frame with no change costs a screen and shows nothing. A scenario is left out only when every hop is unchanged.

**Copy block `view=`.** `before` or `after` from the switch; `after` on a card with no switch; `current` for a
non-plan subject.

## 8. Faithfulness, format and accessibility

- **Invent nothing.** Every claim, colour, string, field and step traces to a real file from the source pack
  or to the plan. Source authority and the per-primitive "most common lie" are in `surface-catalog.md` §3.
- **Sample values** come from fixtures, seed data or tests; otherwise they are marked sample. Never use a
  plausible invented person, amount or id as if it were real.
- **Limits are checked, not fixed.** A payload over a platform limit is a finding in the fold, never silently
  trimmed.
- **Screens** use the project's real tokens, components and icons. The Before's own contrast failures are shown and noted in the fold, not silently fixed.
- **Narrow check.** Every primitive defines what 360 px means for it (`surface-catalog.md`); it is reflow only
  where the real surface reflows. A frame that reflows carries `class="pv-reflow"`, which gives its card a
  width switch.
- **Accessibility.** WCAG-AA text contrast (4.5:1) and 3:1 for UI glyphs in both page themes; content stays
  real text; colour is never the only signal (marks differ by outline style and glyph); each `pre` that
  scrolls is focusable (`tabindex="0"`).

**Format.** Pick the format per surface for the most precise review.

- **Live HTML is the default for every surface**, because it can be clicked, read, copied and switched. A web
  or app UI is always live HTML.
- **Text surfaces are never pictures.** CLI output, chat text, API payloads, logs, email text, config and diffs
  are precise only as text.
- **A picture is added beside the live mockup, never instead of it,** only where pixels carry what the
  reviewer must judge: (a) the Before of an existing screen whose change is visual, captured from the running
  app; (b) a surface rendered by something the project does not control, where the look matters (a native
  widget, a third-party unfurl, an email client's rendering, a PDF); (c) canvas, chart, map, image or video.
- **Real captures only:** a running app, a screenshot the project's tests already produce, or a file the user
  gives; never drawn or generated. Each carries a caption with its source and capture time. With nothing to
  capture, the frame's chrome bar reads "no capture", so a reviewer knows the look was not checked.
- **Storage.** WebP or JPEG, at most 1400 px wide, in `shots/`, referenced by relative `<img src>`, never
  base64.
- **Whole screens from the real components.** A screen frame draws the whole screen the actor sees, every
  region built from the app's own components: their markup, classes and tokens copied from source, not an
  approximation or a sketch box for an unchanged region. A developer builds from this frame, so the unchanged
  surroundings are part of its precision. Page size is a warning, never a reason to cut a screen. An email or
  document template longer than about two screens may be cut to the part the plan changes, copied from the
  template's own markup with its `<style>` kept, and captioned "Excerpt of `<file>`: the rest is unchanged".
