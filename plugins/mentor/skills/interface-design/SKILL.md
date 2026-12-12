---
name: interface-design
description: |
  Designs, refactors, audits and verifies product interfaces (web, app, any
  screen) on one principle set: lowest text, no noise messages, in-place icon
  controls instead of text buttons, actions at the inline-end, borderless,
  polished motion; accessibility wins every conflict. Use whenever a UI
  should be designed ("design the UI for …", "design this screen"), reworked
  ("refactor this screen to our principles", "clean up this UI", "make it
  textless and fix it") or judged ("make this self-explanatory", "too much
  text", "users don't know what to click", "too many toasts", a UI review of
  spacing, borders or action placement). Modes: design (new UI) and refactor
  (existing UI) edit real source; audit returns findings at file:line; verify
  checks a change. Design, refactor and verify on HTML/CSS/JS stacks need
  modern-web-guidance. Not for a mockup review page (previewing), a
  feature end to end (planning), a code refactor with no UI goal, marketing
  visuals, prose editing, grilling a plan or design, or code/PR review.
---

# Interface Design

## Host portability

Use a structured question UI when the host offers one; otherwise ask the same focused question directly and wait for the answer. If delegated agents are unavailable or prohibited, perform the required research, review, or implementation serially and retain the same evidence, scope, and verification contract. Treat Mentor helpers as optional host integrations: resolve them with `PLUGIN_ROOT` first, then `CLAUDE_PLUGIN_ROOT`; if neither is available, work from the repository's durable `.mentor/` artifacts and report any state action that cannot be performed safely. This rule overrides later host-specific tool names, preserving user choice and plan continuity across hosts.

Design new interfaces, refactor existing ones, review them, and verify changes to them, so
that what to do next is obvious **without explanatory copy**. The governing principle:

> Remove the need to explain the interface, not the labels and cues that make it understandable.

"Textless" means **minimal explanatory copy**, never zero text. A shorter screen is not
evidence of a better one: a valid change can *add* a three-word label while removing a
paragraph. Design for a working product, not a landing page: every screen is organized
around the user's task, the actions available, and the system's response.

**One principle set, four modes.** Design, refactor, audit and verify apply the same conflict
order, the same five principles and the same two references —
[`references/design-principles.md`](references/design-principles.md) and
[`references/content-and-interaction-rules.md`](references/content-and-interaction-rules.md).
They differ only in output: design and refactor edit source, audit writes findings, verify
writes checks. A screen designed here, then audited, comes back clean, and a refactor makes
the same changes an audit of that screen proposes.

## Conflict order

When goals collide, the higher one wins:

1. **Safety, accessibility, data integrity**
2. **Task clarity and discoverability**
3. **The five principles** below
4. **Visual minimalism**

Hover reveal of routine row tools is an **accepted pattern, not a task-clarity finding**,
when every mitigation is present: the tools also reveal on `:focus-within`, they are visible
by default under `@media (hover: none)`, each task context has a visible entry point (its add
control, such as the header's `+`; with no add action, its main task's own controls — filters,
sort, the rows — already visible), and the pointed or focused row shows a lift cue. Together
they let keyboard, touch and mouse users find the tools without the main task depending on
discovery, so a missing mitigation is a finding.

## The five principles

Each is a rule with its reason. The concrete mechanics (CSS, timings, fallbacks) are in
[`references/design-principles.md`](references/design-principles.md).

1. **Explain by structure, not copy; send no noise messages.** Cut decorative and redundant
   text, and show results as an inline state change at the place of the action instead of a
   toast, snackbar or banner. A message the user must read and dismiss costs attention the
   task needed, and an inline state stays where the eye already is.
2. **No dedicated text buttons where an icon or in-place edit is unmistakable; act in
   place.** Prefer an icon control with an accessible name, a field that grows out of its
   trigger, and titles that edit where they are shown; keep a visible label only where a glyph
   could mean several things in context. Every text button is copy the user has to read
   before acting.
3. **Group actions at the inline-end.** Header actions sit at the top inline-end, row tools
   at the row's end, with the main action at the outer edge; use logical properties so RTL
   flips the layout. One predictable place means no hunting.
4. **Borderless.** Separate with space, background tint and elevation (a pointed or focused
   row lifts), never container borders or dividers. Lines add visual noise without adding
   meaning; a control's own outline (a checkbox ring, a focus ring) is not a container border
   and keeps 3:1 contrast.
5. **Polished motion.** Springs via `linear()` after an `ease-out` fallback, `@starting-style`
   entry, tools sliding in from the inline-end; under reduced motion, fades only, with colour
   transitions kept. Motion shows where something came from and went; reduced-motion users
   still need the state change.

**Accessibility guards** (they outrank the principles, every mode):

- Every icon control has an accessible name that names its outcome and, in a list, its row.
- A placeholder is never a field's only accessible name.
- Errors stay as words beside the field, with the recovery step.
- An inline state that replaces a toast is announced through a polite live region.
- When a control is swapped or removed in place, focus moves to its replacement or a
  sensible neighbour, never to the page body.

## When NOT to use

- **A review page of mockups** for a plan or subject ("mock it up as a page I can comment
  on") — `previewing`. This skill builds the real screen; it never writes mockup files.
- **Planning a whole feature end to end** (data, API, UI, tests, ship) — `planning`; a plan
  may call this skill for its UI.
- **Marketing or brand visuals** (a landing-page hero, display type, gradient art) — the
  principles fight a page whose job is persuasion.
- **Prose is the task** — an article, docs, release notes, marketing copy. Text that *is* the
  user's content (descriptions, quotations, records) is never this skill's to cut.
- **Judging a written plan's quality, or pressure-testing a design by questions** ("poke holes
  in this design") — `/mentor:grill`. Reviewing the UI a plan *proposes* is fine: treat the plan
  as a description input.
- **Several variants to compare and pick from** ("try three layouts and let me pick") — the
  prototype playbook, through `planning`.
- **Code or PR review** of a UI component's logic, or a **code refactor with no UI goal**
  (state into a reducer, split a hook) — refactor mode changes what users see and do.

## Step 0 — Mode and inputs

**Pick the mode from the ask** and state it in the first line of the reply:

| Mode | The ask sounds like |
|---|---|
| **design** | "design the UI for …", "we need a settings page", "design this screen" when it has no source yet — a UI that does not exist yet |
| **refactor** | "refactor this screen to our principles", "rework this page", "clean up this UI", "make it textless and fix it", "apply the design principles to X" — change an existing UI |
| **audit** | "review this screen", "make this self-explanatory", "too much text", "users don't know what to click", "how should this work?" — judge it |
| **verify** | "check the change works", "verify the new empty state is clear" — check a change already made |

An ask to change an existing UI is **refactor**; an ask to judge it is **audit**. A change verb
("refactor", "rework", "clean up", "fix", "apply the principles") or a named change ("remove the
descriptions", "make it in-place style", "move the actions right") is refactor; a quality goal alone ("make this self-explanatory", "make it
textless") stays audit, and becomes refactor with "and fix it" or "rework it in the code". When both are asked ("review it and fix it"),
refactor: its report carries the findings it applied.

**Inventory the inputs** and let them cap your claims:

| You have | You may claim | You may not claim |
|---|---|---|
| Source code | What the markup, copy, styles and handlers do | How it renders or behaves at runtime, unless you ran it |
| Screenshot | What is visible in that frame | Hover, focus, keyboard, other states, motion |
| Description, flow notes, a plan's proposed UI, or a preview mockup (`mentor:previewing`) | Issues in the described or drawn structure, including a state drawn only on hover | Anything about the real app — label output as a design spec |
| A running app + browser tools | What you observed and executed | Accessibility conformance or real-user comprehension |

## Step 1 — Setup check

Identify the surface's stack. **HTML/CSS/JS stack** — web, PWA, Electron, Tauri, Capacitor,
webviews — before **design**, **refactor** or **verify**: confirm `modern-web-guidance:modern-web-guidance`
(or the host's equivalent) is in the active skills list. If it is missing, stop and give the
install command, `npx modern-web-guidance@latest install`; its guides carry the current
platform patterns this skill's mechanics depend on.

- **Audit** notes its absence in the reply and continues.
- **Its CLI cannot reach the network** → proceed and record it under Evidence → *Not tested*.
- **Present** → consult it (search → retrieve) for each web pattern the design, refactor or
  change uses — a hover/focus reveal, an entry transition, a spring easing, an inline form error,
  a live region — and follow its fallbacks.
- **Native, CLI and chat surfaces** skip it; translate the principles to the platform
  (`references/design-principles.md` → *Beyond the web*).

**Called inside an approved mentor run**, never block: proceed without it, record the gap
under *Not tested*, and say so in the reply so the caller can log it as a `review?: needed`
row. Whether you are inside a run comes from the caller's brief or the conversation; this
skill reads no mentor state.

## Step 2 — Establish the task

For each screen in scope: the user's goal, the main action per task context (a list header,
a form, a dialog), constraints (permissions, data rules, devices), and the existing
conventions — component library, design tokens, product terminology, language, i18n setup,
text direction. Read the real files before describing them. When the project has a design
system, its tokens and components supply the values (colour, spacing, shadow, duration) and
the principles govern structure and behaviour. Record material assumptions in one line each.

## Step 3 — Design and refactor (the edit modes)

**Where they write:** the project's real UI source files. Never a standalone mockup HTML file
(nothing under `docs/`, `mockups/` or similar); a review page of mockups is `previewing`'s
job.

- **The project has no UI source to write into** (no frontend or UI stack in the repo) → ask
  the user where the UI lives or which stack to start in; write nothing until answered. Inside
  an approved run, take the stack from the caller's brief, or return the gap as a finding
  instead of asking.
- **Inside a mentor plan before approval** → write nothing; return the design or the proposed
  refactor as a spec in the reply (planning and previewing own that stage).

**Scope rule (both modes).** Apply every change confined to the named surfaces and their own
children: copy, labels, accessible names, which action is primary, grouping and order,
inline-end groups, borderless and elevation treatment, motion, states, in-place editing, the
`+` that grows into its field. Do **not** apply a change that touches routing, data, business
rules, permissions, navigation, or a shared component other screens render: list it as
*needs a plan* with a one-clause reason, unapplied — and so is anything else Step 4 tags
*needs a plan* (a workflow change, moving functionality between screens, a new shared
component). Reuse the project's components and tokens.

### Design (new UI)

1. **Model the task** (Step 2) and every state that can occur
   ([`references/content-and-interaction-rules.md`](references/content-and-interaction-rules.md)
   → *States checklist*).
2. **Build each task context** to the five principles: choose controls by
   `references/content-and-interaction-rules.md` → *Interaction rules*, and apply the mechanics
   in [`references/design-principles.md`](references/design-principles.md).
3. **Audit your own result** against the rules (Step 4), fix what you find, then **verify**
   it (Step 5) with what the environment allows.

### Refactor (existing UI)

1. **Audit the named surfaces first** (Step 4). Its findings are the change list; nothing
   outside them is reworked.
2. **Apply every *small fix*** under the scope rule, using the mechanics in
   `references/design-principles.md`. List every *needs a plan* item, unapplied.
3. **Preserve** behaviour, data, handlers, semantics and keyboard operation; when strings live
   in locale files, change the entries in every language present.
4. **Verify your own changes** (Step 5) and report them in the same evidence buckets.

## Step 4 — Audit

Read [`references/content-and-interaction-rules.md`](references/content-and-interaction-rules.md)
before classifying anything. Then:

- **Classify every piece of visible copy by purpose**: essential · redundant · decorative ·
  contextual help · *content* (user-authored or task data — out of scope, never cut). Never
  classify by element name, string length, or keywords like "description" or "quote".
- **Find the interaction problems**: a buried or ambiguous next action, competing primary
  emphasis, routine actions in overflow, hover reveal missing a mitigation, icon controls
  without an accessible name or with an ambiguous meaning, a placeholder or tooltip as the only
  carrier of essential information, toasts doing an inline state's job, and missing states.
- **Check the principles' mechanics**: container borders or dividers, text buttons where an
  icon or in-place edit is clear, actions off the inline-end, physical left/right properties,
  motion without fallback or reduced-motion handling, a state change that moves (tool reveal,
  entry, the add field, removal) with no principle-5 motion, focus lost on swap or removal.
- **Ask the four first-time-user questions** at each main screen and state: could they
  identify the task, locate the next action, predict its outcome, understand the result?
  Answering them is inference, not a usability result.

Tie every finding to a surface and a `file:line` (or a screenshot region). For each, say what
to **remove, retain, rename, regroup, restyle, or disclose progressively**, with a one-clause
reason, and tag its size:

- **small fix** — confined to the named surfaces (a screen or component and its own children);
  touches copy, labels, accessible names, which action is primary, controls (including in-place
  editing and the `+` that grows into its field), ordering, grouping, states, borders and
  elevation, motion or action placement — including replacing a one-field dialog with its
  in-place field, and a restorable delete's confirmation with an inline undo, on the same
  surface; uses components and tokens the project already has; changes no routing, data,
  business rule, permission, navigation, or workflow.
- **needs a plan** — merging, splitting, adding, or reordering steps in a flow; moving
  functionality between screens; navigation; a shared component other screens also render;
  a new shared component. Say in one clause why each needs agreement first.

An audit writes no files: the review is its whole output, and applying it is a refactor run
or follow-on work. Never tell the user you are not allowed to make changes they asked
for. When small fixes span more than ~3 surfaces, say once that they are worth planning
together. [`references/before-after-examples.md`](references/before-after-examples.md) shows the
target shape, including what must *not* be removed.

## Step 5 — Verify (verify mode, and the end of design and refactor)

Check a change without editing it further. Run what the project already has and what the
environment allows:

- the relevant existing checks (typecheck, lint, unit/component tests for the changed files);
- with a runnable app and browser tools: each changed screen at ~360px and a desktop width;
  each changed state; a keyboard-only pass (tab order, visible focus, Enter/Space/Esc, focus
  after a swap or removal); hover-revealed tools under `:focus-within` and emulated
  `(hover: none)`; `prefers-reduced-motion: reduce`; and `dir="rtl"` when the product ships
  an RTL locale;
- re-read the diff against the *Fails if* lines of each case in
  [`references/acceptance-tests.md`](references/acceptance-tests.md) whose fixture resembles
  the changed screen, chosen from its *Contents* list; the *must not trigger* cases never apply.

## Output

Size the output to the ask; the minimal-copy preference is for the product UI, not for your
engineering explanation.

```markdown
**Mode:** design | refactor | audit | verify · **Input:** source | screenshot | description · **Stack:** … (modern-web-guidance: used | missing | n/a)

| # | Surface (`file:line`) | Finding or change | Class | Proposed change | Size | Why |
|---|---|---|---|---|---|---|
| 1 | ProjectsDashboard `L12` | "Unlock your productivity" hero above the list | decorative | remove | small fix | competes with the list; says nothing actionable |

**Evidence** — Observed: … · Executed: … · Inferred: … · Not tested: …
```

- **Design and refactor:** list the files changed and, per task context, the decisions or the
  findings applied (controls, action group, states, motion, accessible names), then every
  *needs a plan* item left unapplied, then the verify rows and Evidence.
- **Verify mode:** one `Check · Result` row per check, with any new problem as a finding row.
- **Every mode:** a check you could not run goes under *Not tested* with the reason, never
  rounded up to a pass. Never claim accessibility conformance from a partial check, or user
  comprehension without real users.

## References

| File | Read when |
|---|---|
| [`references/content-and-interaction-rules.md`](references/content-and-interaction-rules.md) | Every run, every mode — before classifying copy or choosing controls |
| [`references/design-principles.md`](references/design-principles.md) | Every run, every mode — the mechanics behind each principle |
| [`references/before-after-examples.md`](references/before-after-examples.md) | Writing a change; unsure whether something may go |
| [`references/acceptance-tests.md`](references/acceptance-tests.md) | Step 5's self-check, or when testing changes to this skill |
| [`references/rationale.md`](references/rationale.md) | Only when editing this skill or about to override one of its rules |
