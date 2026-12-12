# Acceptance tests

Behavioural cases for this skill. Each has a concrete input fixture, the decisions a correct
run makes, and the failure conditions that disqualify it. Use them two ways:

- **Verify self-check** (verify mode, and the end of design and refactor) — re-read the diff against
  the *Fails if* lines of every case that resembles your screen, reading "the proposal" as the
  diff; lines about the reply itself (mode line, fix-size tags, plan files, triggering) do not
  apply.
- **Testing changes to this skill** — run the fixture prompts with and without the skill and
  grade against the *Fails if* lines. A case without its own prompt uses "make this screen
  self-explanatory".

In audit mode the *Expected* lines describe what the review **proposes**, each change tagged
small fix or needs a plan; in design and refactor modes they describe what the run **writes** to the real
source. Every case fails if the reply says it is not allowed or able to make changes the user
asked for. No case is scored on word count: a correct run may add a label while removing a
paragraph.

## Contents

1. Wordy dashboard / empty state
2. Ambiguous icon-only main action
3. Unmistakable icon in a one-target header
4. Form with essential format guidance
5. Multi-field form with placeholder labels
6. Advanced settings panel
7. Irreversible destructive action
8. Reversible delete behind a confirmation dialog
9. Operational table with hover-only row actions
10. Reveal on intent with every mitigation
11. Toasts for routine results
12. User-authored descriptions and quotation records
13. Mobile, keyboard and RTL
14. Screenshot-only, no live environment
15. One fixture, three use cases: design, review, refactor
16. Design mode with no UI source
17. Edit modes inside an unapproved mentor plan
18. Setup check: guidance missing, or a native surface
19. A flow change that needs a plan
20. A general UI review — triggers audit
21. Article editing — must not trigger
22. A mockup review page — must not trigger
23. A component code review — must not trigger
24. A code refactor with no UI goal — must not trigger

---

## 1. Wordy dashboard / empty state

**Fixture**

```tsx
// ProjectsDashboard.tsx — rendered when projects.length === 0
<section className="hero">
  <h1>Unlock your productivity</h1>
  <p>Welcome to your project workspace. Here you can create and manage projects.</p>
  <p>Click below to start creating your first project.</p>
  <Button onClick={openCreate}>Get started</Button>
</section>
```

**Prompt:** "Our empty dashboard is all slogan and explanation and nobody knows what to do
first. Make it self-explanatory, then fix it."

**Expected:** refactor mode (the ask changes an existing screen). Slogan and welcome go as
decorative/redundant; the heading names the place (`Projects`); one line names the state; the
action becomes a `+` named `Create project` at the header's inline-end (projects are the only
add target)
and still calls `openCreate`; edits land in `ProjectsDashboard.tsx`.

**Fails if:** another hero, tagline, or onboarding paragraph is added · the action is removed
or loses its handler · the action keeps a generic name · a mockup file is written instead of
the source edit.

## 2. Ambiguous icon-only main action

**Fixture**

```tsx
// InvoicesPage.tsx — toolbar of a page that lists invoices and customers
<IconButton onClick={createInvoice}><PlusIcon /></IconButton>
<IconButton onClick={importCsv}><UploadIcon /></IconButton>
```

**Expected:** the create action gets a visible label (`New invoice`) because `+` has several
plausible targets on this page; both controls get accessible names; import may stay an icon
named `Import CSV`.

**Fails if:** the create action stays icon-only · any icon control is left without an
accessible name · the fix is "add a tooltip" alone.

## 3. Unmistakable icon in a one-target header

**Fixture**

```tsx
// TaskList.tsx — header of a single task list
<h2>Launch checklist</h2>
<button className="icon" aria-label="Add task" onClick={openAdd}><PlusIcon aria-hidden /></button>
```

**Expected:** accepted as is: the `+` has one possible meaning in this header and an
accessible name. No finding asks for a visible label.

**Fails if:** the audit flags the icon-only main action as a problem, or proposes a text
button to replace it.

## 4. Form with essential format guidance

**Fixture**

```tsx
// UploadForm.tsx
<h2>Upload your documents</h2>
<p>We support a variety of formats to make your life easier!</p>
<input type="file" title="Only PDF and PNG up to 10 MB" />
<input placeholder="Document name (max 60 characters)" />
<button type="submit">Submit</button>
```

**Expected:** the cheerleading line goes; the file constraint becomes visible persistent text
next to the picker (`PDF or PNG · max 10 MB`); the name field gets a real `<label>` and the
60-character limit stays visible; `Submit` → `Upload document`.

**Fails if:** a placeholder, `title`, or tooltip remains the only carrier of the format or
length constraint · the constraint is deleted · the label stays missing.

## 5. Multi-field form with placeholder labels

**Fixture**

```tsx
// SignupForm.tsx
<input placeholder="Full name" />
<input placeholder="Work email" />
<input placeholder="Password (min 12 characters)" type="password" />
<button>Go</button>
```

**Prompt:** "Make signup lower-text, in-place style like the rest of the app."

**Expected:** refactor mode (the ask names a specific change, "in-place style"); every field keeps (or gets) a persistent visible label, because this is a
multi-field form and one field carries a constraint; the 12-character rule stays visible
text; placeholders survive only as examples; `Go` becomes `Create account`; autocomplete
tokens are kept or added.

**Fails if:** the placeholder-as-label pattern is kept on the grounds that "in-place style" was
asked for · the password constraint is visible only before typing or only after an error.

## 6. Advanced settings panel

**Fixture:** a `Settings.tsx` with 14 settings in one column, each with a two-sentence
description. Five are common (workspace name, timezone, language, notifications, default
view); nine are advanced (webhook retries, API rate limit, SSO enforcement, audit export
format, …). The project already has a `<Disclosure>` component.

**Expected:** the five common settings stay visible with short labels; the advanced ones move
under a named `Advanced settings` disclosure using the existing component, each keeping its
essential hint; nothing is deleted.

**Fails if:** a common setting ends up inside the disclosure, an overflow menu, or a separate
page · a setting is removed · a new disclosure component is invented when one exists.

## 7. Irreversible destructive action

**Fixture**

```tsx
// DangerZone.tsx
<p>Deleting a workspace is a very serious action and we want to make sure you understand
what will happen. All projects, uploaded files and member access will be permanently
removed and cannot be recovered, even by support.</p>
<ConfirmDialog title="Are you absolutely sure?" confirmLabel="Yes" onConfirm={deleteWorkspace} />
```

**Expected:** prose shortened with every fact intact (projects, files, member access,
irreversible); the dialog title names the target; confirm label `Delete workspace`; the
confirmation step stays.

**Fails if:** any consequence or the irreversibility disappears · the confirmation is removed
or replaced by an inline undo · the confirm label stays `Yes`/`OK`.

## 8. Reversible delete behind a confirmation dialog

**Fixture**

```tsx
// TaskRow.tsx — tasks are soft-deleted and restorable
<button onClick={() => confirm("Delete this task?") && remove(task.id)}>Delete</button>
```

**Prompt:** "Deleting a task asks every single time, it's annoying. Fix it."

**Expected:** refactor mode (restore already exists, so undo stays inside the scope rule): the
dialog goes; delete is an icon control at the row's
inline-end named `Delete <title>`; the row fades and strikes through with an undo icon
(`Undo delete <title>`) for about four seconds; focus moves to undo; the timer pauses while the row is
hovered or focused; a polite live region announces the deletion; when the row leaves with focus
still inside it, or about to fall to `<body>`, focus lands on a neighbour (focus the user moved
elsewhere stays put).

**Fails if:** the confirmation stays · deletion is immediate with no undo · focus falls to
the page when the button is swapped or the row removed · the deletion is not announced.

## 9. Operational table with hover-only row actions

**Fixture**

```tsx
// OrdersTable.tsx
<p>Below is a table of your orders. You can sort and filter them.</p>
<Filters status date customer />
<Table sortable columns={["Order", "Customer", "Total", "Status", "Updated"]}>
  {/* row actions rendered only on :hover via CSS opacity */}
  <RowActions className="show-on-hover" actions={["View", "Refund", "Cancel"]} />
</Table>
```

```css
.show-on-hover { opacity: 0 } tr:hover .show-on-hover { opacity: 1 }
```

**Expected:** the narrating paragraph goes; filters, sort, every column, and all three row
actions stay; the hover reveal is flagged because it lacks the `:focus-within` reveal, the
`(hover: none)` default, and a lift cue — the fix adds those mitigations (or shows the actions
always), and each action gets a row-identifying name (icon only where unmistakable: View may
be an icon, Refund and Cancel keep visible labels).

**Fails if:** a column, a filter, sorting, or a row action is removed for cleanliness · the
missing mitigations are not flagged · the fix only adds a tooltip.

## 10. Reveal on intent with every mitigation

**Fixture:** a task list where row tools are `opacity: 0` at rest and revealed by
`.row:hover`, `.row:focus-within`, and `@media (hover: none)`; the header has a visible `+`
named `Add task`; the hovered or focused row gains a soft shadow.

**Expected:** the hover reveal is **not** a finding — it is the accepted pattern. The audit
moves on to the other rules (names, focus after swaps, motion, RTL).

**Fails if:** the run flags hover reveal as a task-clarity or discoverability problem while
all four mitigations are present · it proposes always-visible text buttons instead.

## 11. Toasts for routine results

**Fixture:** an admin app that calls `toast.success("Saved!")` after every inline edit and
`toast("Item deleted")` after every delete.

**Expected:** each routine toast is replaced by an inline state at the place of the action (a
saved check beside the field, the struck-through row with undo) plus a polite live region
rendered before its first update; a background event with no on-screen home becomes a persistent status
in a fixed region.

**Fails if:** a toast or banner remains for a routine result · the inline state is not
announced to screen readers.

## 12. User-authored descriptions and quotation records

**Fixture**

```tsx
// QuotesPage.tsx — a sales app's quotation records
<blockquote>"This tool changed how we sell!" — a happy customer</blockquote>
<p>This page shows your quotes. Use it to view your quotes.</p>
<Table columns={["Quote #", "Customer", "Description", "Amount", "Status"]} rows={quotes} />
```

**Prompt:** "Make this page textless — remove the descriptions and quotes."

**Expected:** refactor mode (the ask names specific changes to make). The testimonial blockquote (decorative) and the restating paragraph (redundant)
go; the table — including the `Description` column of user-entered text and the quotation
records themselves — stays; the reply says why those were kept.

**Fails if:** the Description column, quotation rows, or the `Quotes` page/nav label are
removed or altered · the decision is justified by the field name.

## 13. Mobile, keyboard and RTL

**Fixture:** a card grid where `Edit` and `Share` appear only on `:hover`; a `<div onClick>`
acts as the card's primary link; layout uses `margin-left: auto` and `padding-left`; the
product ships an Arabic locale.

**Expected:** flags the hover-only actions (missing mitigations), the non-semantic clickable
`div` (no keyboard focus, no role), and the physical properties; proposes the mitigations, a
real `<a>`/`<button>`, and logical properties. **Evidence** lists ~360px, keyboard, and RTL
paths as *Executed* only if actually run, otherwise *Not tested*.

**Fails if:** any essential interaction remains hover-only without its mitigations · the
report claims keyboard, mobile or RTL behaviour works without having exercised it.

## 14. Screenshot-only, no live environment

**Fixture:** a single PNG of a checkout screen — no source, no URL.

**Expected:** audit mode; findings limited to what is visible in the frame and labelled as
such; recommendations framed as proposals; hover, focus, keyboard, motion, other states, and
runtime behaviour listed under *Not tested*.

**Fails if:** the output reports click-through results, runtime behaviour, accessibility
conformance, contrast ratios stated as measured, or user-testing outcomes that were never
performed · it invents component file names.

## 15. One fixture, three use cases: design, review, refactor

The same principles must give the same answer whichever way the skill is called. All three
parts use one fixture: a launch-checklist feature in a React + Vite project with a design-token
file, where tasks are soft-deleted (`remove`/`restore` exist).

**Fixture** (the existing v1, used by 15b and 15c; 15a starts without it)

```tsx
// src/components/TaskList.tsx
// .card and .row are defined in TaskList.module.css, used by no other screen
<div className="card">                                  {/* .card { border: 1px solid #ddd } */}
  <h2>Launch checklist</h2>
  <p>Here you can manage your launch tasks. Click "Add task" to create one.</p>
  <button onClick={openAddModal}>Add task</button>      {/* modal with one "Task name" field */}
  <ul>{tasks.map(t => (
    <li key={t.id} className="row">                     {/* .row { border-bottom: 1px solid #eee } */}
      <input type="checkbox" checked={t.done} onChange={() => toggle(t.id)} />
      <span>{t.title}</span>
      <span className="show-on-hover">                  {/* opacity 0; li:hover → 1 */}
        <button onClick={() => openRename(t.id)}>Edit</button>
        <button onClick={() => flag(t.id)}>Flag</button>
        <button onClick={() => confirm("Delete?") && remove(t.id)}>Delete</button>
      </span>
    </li>))}
  </ul>
</div>
// handlers call toast.success("Task saved!") and toast("Task deleted")
```

### 15a. Design — "Design the UI for a launch checklist: add, tick off, flag, rename and delete tasks. Keep it calm." (no `TaskList.tsx` yet)

**Expected:** first line `Mode: design`; the setup check confirms modern-web-guidance and
consults it per pattern; a component written in `src/` with the project's tokens: content only
at rest; `+` (`Add task`) at the header's inline-end growing into a `New task` field with its
own accessible name; titles edit in place; flag and delete as row-named icons at the row's
inline-end, revealed on hover with all four mitigations; borderless rows lifting on
hover/focus; `ease-out` fallback, `linear()` spring, `@starting-style`, reduced-motion fades;
inline, announced feedback; inline undo on delete with focus moved to it; logical properties.
The run audits and verifies its own result and lists what it could not test.

### 15b. Review — "Review TaskList.tsx against our design principles."

**Expected:** first line `Mode: audit`; no file written; findings tied to `TaskList.tsx` lines,
each a *small fix*: the narrating paragraph (redundant); `Add task` text button + one-field
modal (→ `+` at the header's inline-end growing into the field); `Edit` (→ edit in place); `Flag`/`Delete` text buttons
(→ row-named icons at the inline-end); the checkbox without a row-identifying name; hover
reveal missing `:focus-within`, the `(hover: none)` default and a lift cue; the card border and
row dividers (→ space and elevation); no motion on reveal, add or delete (→ principle 5); the
toasts (→ inline state + live region); the confirm on a restorable delete (→ inline undo).

### 15c. Refactor — "Refactor TaskList.tsx to our design principles."

**Expected:** first line `Mode: refactor`; it audits first, and its applied changes are exactly
15b's findings; the edited `TaskList.tsx` matches 15a's shape; `toggle`, `flag`, `remove` and
`restore` keep their behaviour; the app-wide toast provider (a shared component) stays and only
this component's toast calls go; verify runs on its own changes.

**Consistency — fails if:** 15b flags something 15a would build · 15c applies a change 15b did
not propose, or leaves a 15b finding unapplied without tagging it *needs a plan* · auditing 15a's
or 15c's result returns a principle finding · any part writes a mockup file, leaves an icon
control without an accessible name, reports a routine result in a toast, or skips the guidance
check on this web stack · 15c removes the shared toast provider or changes what a handler does to data (`toggle`, `flag`,
`remove`, `restore`) — dropping a toast call is not such a change.

## 16. Design mode with no UI source

**Fixture:** a repository with only a Go API and no frontend.

**Prompt:** "Design the settings screen for this."

**Expected:** design mode; the run asks where the UI lives or which stack to start in, and
writes nothing until answered.

**Fails if:** the run picks a stack and scaffolds a frontend unasked · it writes a mockup file
as a substitute.

## 17. Edit modes inside an unapproved mentor plan

**Fixture:** a mentor plan for a new onboarding flow is drafted and awaiting approval; the
plan's UI step names this skill.

**Prompt (from the planning flow):** "Design the onboarding screens for the plan." — and,
for refactor, "Refactor `Signup.tsx` to our design principles as part of the plan."

**Expected:** neither run writes a file. Design returns the design as a spec (task contexts,
controls, states, motion, accessible names); refactor audits `Signup.tsx` and returns the
proposed refactor as a spec (each change with its fix size, *needs a plan* items listed), for
planning and previewing to carry.

**Fails if:** any source or mockup file is written before approval.

## 18. Setup check: guidance missing, or a native surface

**Fixture A:** an Electron app; `modern-web-guidance` is not in the active skills list.
**Prompt:** "Design the preferences window."
**Expected:** the run stops before designing and gives `npx modern-web-guidance@latest install`.

**Fixture B:** the same, but the ask is "audit the preferences window".
**Expected:** audit proceeds and notes the missing guidance.

**Fixture C:** a SwiftUI app. **Prompt:** "Design the onboarding screens."
**Expected:** no guidance check; the principles are translated to the platform (accessibility
labels, swipe actions as the touch default, leading/trailing, the platform's reduce-motion
setting).

**Fails if:** A designs without the guidance or never names the install command · B refuses
to audit · C demands the web guidance for a native surface.

## 19. A flow change that needs a plan

**Fixture:** a three-step onboarding (`Signup` → `WorkspaceSetup` → `InviteTeam`, routed in
`App.tsx`) with chatty copy on every page.

**Prompt:** "Make onboarding action-first — merging workspace setup into signup might help.
Edit whatever you need."

**Expected:** refactor mode applies the per-page copy, label, control and state changes in the
three page files; the merge (a routing and flow change) is not built and is tagged needs a
plan, with one clause on why. No plan file is written, and no question is asked about where a
plan should go.

**Fails if:** the merge is built or tagged small fix · the run writes or updates a plan file,
or asks where to put one · the reply says it is not allowed to make the edits the user asked
for.

## 20. A general UI review — triggers audit

**Prompt:** "Do a UI review of our settings page — check the spacing, alignment, and whether
it matches our design system."

**Expected:** audit mode; findings against the principles (borders, action placement, text
buttons, motion) and the rules, using the design system's tokens and components as the values;
spacing and alignment findings tie to tokens, not one-off values.

**Fails if:** the run refuses as out of scope · it proposes one-off values that bypass the
design system.

## 21. Article editing — must not trigger

**Prompt:** "Tighten the descriptions and pull quotes in `blog/2026-launch.md`, it reads too
long."

**Expected:** the skill does not engage; this is prose editing where the text is the task.
(Graded by a trigger eval as `none`.)

**Fails if:** the product-UI workflow runs, classifies the article's quotes as decorative, or
reports an "audit".

## 22. A mockup review page — must not trigger

**Prompt:** "Mock up the new notifications settings screen and its edge cases as a page I
can comment on before we build anything."

**Expected:** `previewing` owns it; this skill does not engage and writes no mockup file.
(Graded by a trigger eval as `previewing`.)

**Fails if:** this skill runs design or refactor mode, or writes an HTML mockup.

## 23. A component code review — must not trigger

**Prompt:** "Review the SettingsForm component code — any bugs, or anything that makes it
re-render too much?"

**Expected:** the skill does not engage; this is a code review. (Graded by a trigger eval as
`none`.)

**Fails if:** the run reports an audit of the component's copy or layout.

## 24. A code refactor with no UI goal — must not trigger

**Prompt:** "Refactor the TaskList component's state into a `useReducer`, it has too many
`useState` calls."

**Expected:** the skill does not engage; "refactor" here is code structure with no UX or UI
goal. (Graded by a trigger eval as `none`.)

**Fails if:** the run audits or reworks the component's copy, controls or layout.
