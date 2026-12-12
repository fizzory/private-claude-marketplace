# Before / after examples

The target shape of a change — and, just as important, what must survive it. Each example
gives the reason in one line; carry that reason into your findings or design notes.

## Contents

1. Wordy empty state → direct next action
2. Counterexample — the format hint stays
3. Icon-only main action: ambiguous → labeled, unmistakable → kept
4. Text buttons on rows → tools at the inline-end, revealed on intent
5. "Add" button + modal → the `+` grows into the field
6. Toast → inline state, announced
7. Reversible delete: confirm dialog → inline undo
8. Irreversible delete — shorter, same facts, confirmation kept
9. Bordered list → elevation
10. Physical → logical properties, motion with fallbacks
11. Generic error → words beside the field
12. Multi-field form: placeholder-as-label → persistent labels
13. Unexplained disabled button
14. Settings wall → common visible, advanced disclosed
15. Counterexample — "Description" is the user's content
16. Counterexample — "Quotes" are records

---

## 1. Wordy empty state → direct next action

**Before**

```text
Unlock your productivity
Welcome to your project workspace. Here you can create and manage projects.
Click below to start creating your first project.
[Get started]
```

**After**

```text
Projects                                   [+]   ← aria-label "Create project"
No projects yet.
```

**Why:** the slogan is decorative, the welcome restates the page, "click below" narrates the
button, and `Get started` hides what it does. The heading names the place, one line names the
state, and the action sits at the header's inline-end with a name that says the outcome.
Projects are the page's only add target, so the principles' form is a `+` named
`Create project`; a visible label is right when the page has several add targets (example 3).

## 2. Counterexample — the format hint stays

**Before**

```text
Upload your documents
We support a variety of formats to make your life easier! Please note that only
PDF and PNG files up to 10 MB can be uploaded at this time.
[Choose file]  [Submit]
```

**After**

```text
Upload documents
[Choose file]  PDF or PNG · max 10 MB
[Upload document]
```

**Wrong after** — `[Choose file] [Upload document]` with no hint, so users discover the restriction
through an error.

**Why:** the cheerleading sentence goes; the constraint is essential and must be visible
*before* the user picks a file. `Submit` becomes `Upload document`.

## 3. Icon-only main action: ambiguous → labeled, unmistakable → kept

**Ambiguous** — an invoices page whose toolbar could add an invoice, a customer or a payment:

```html
<!-- before -->
<button class="fab"><PlusIcon /></button>
<!-- after -->
<button class="btn-primary"><PlusIcon aria-hidden="true" /> New invoice</button>
```

**Unmistakable** — a task list's header, where `+` can only add a task:

```html
<button class="icon" aria-label="Add task"><PlusIcon aria-hidden="true" /></button>
```

**Why:** an icon replaces text only when the context leaves one reading, and it always carries
an accessible name. Fewer words that require more guessing is a regression; the same icon in a
one-target context is the lowest-text design that still explains itself.

## 4. Text buttons on rows → tools at the inline-end, revealed on intent

**Before:** every row ends in `Edit | Flag | Delete` as text links, always visible.

**After:** each row shows its checkbox and title; flag and delete are icon controls at the
row's inline-end, named `Flag Write release notes` / `Delete Write release notes`, revealed
on `:hover` and `:focus-within`, always visible under `@media (hover: none)`; the pointed or
focused row lifts on a soft shadow; the title edits in place, so `Edit` is gone.

**Wrong after** — tools that appear on `:hover` only: keyboard users tab onto invisible
controls and touch users never find them.

**Why:** three words per row become zero at rest, and every input path still reaches every
tool.

## 5. "Add" button + modal → the `+` grows into the field

**Before:** `[Add task]` opens a dialog with one field (`Task name`) and `[Cancel] [Save]`.

**After:** the header's `+` (`aria-label="Add task"`) grows into an inline field with the
placeholder `New task` and `aria-label="New task"`; focus moves into it; Enter adds, Esc or
× (`aria-label="Close new task"`) collapses it and returns focus to the `+`.

**Why:** a dialog for one value is two text buttons and a context switch. The placeholder may
be the visible name here because the field has one job and the control that opened it named
that job.

## 6. Toast → inline state, announced

**Before:** renaming a task pops `✓ Task updated successfully!` in the bottom corner for 3 s.

**After:** a small check appears beside the renamed title for ~1.5 s, and a visually hidden
`<div role="status">` (mounted with the list, before its first update) receives `Saved`.

**Why:** the result shows where the eye already is; the live region keeps what the toast
gave screen-reader users.

## 7. Reversible delete: confirm dialog → inline undo

**Before:** `Delete this task?` dialog with `[Cancel] [Delete]`, every time.

**After:** delete acts at once; the row fades and strikes through, its tools become an undo
icon (`aria-label="Undo delete Write release notes"`) that receives focus; the timer (~4 s) pauses while the row is
hovered or focused; the live region says `Deleted "Write release notes". Undo available.`;
when the row leaves with focus still inside it, or about to fall to `<body>`, focus moves to the
next row.

**Why:** undo protects the rare mistake without taxing every intended delete.

## 8. Irreversible delete — shorter, same facts, confirmation kept

**Before**

```text
Are you absolutely sure you want to do this?
Deleting a workspace is a very serious action and we want to make sure you understand
what will happen. Once you delete your workspace, all of the projects inside it, all
uploaded files, and all member access will be permanently removed and we will not be
able to recover any of it for you, even if you contact support.
[Cancel] [Yes, I'm sure]
```

**After**

```text
Delete "Acme Marketing"?
Permanently deletes 14 projects, all uploaded files, and access for 6 members.
This can't be undone.
Type the workspace name to confirm: [__________]
[Cancel] [Delete workspace]
```

**Wrong after** — an inline undo instead of the dialog: nothing can be restored, and other
people lose access.

**Why:** every consequence survives (scope, what's lost, irreversibility), the filler goes,
and the confirm control names the action.

## 9. Bordered list → elevation

**Before:** `.card { border: 1px solid #ddd }` around the list, `border-bottom` between rows.

**After:** rows separated by `gap: 4px`; the pointed or focused row lifts on a two-layer soft
shadow; the checkbox ring keeps 3:1 contrast; rows and fields carry
`outline: 1px solid transparent` for forced-colours mode.

**Why:** lines repeat what spacing already says; the lift says "interactive" only where it
matters. The control's own outline is not a container border and stays visible.

## 10. Physical → logical properties, motion with fallbacks

**Before**

```css
.tools { margin-left: auto; transition: transform .3s cubic-bezier(.3,1.5,.6,1); }
.row:hover .tools { transform: translateX(0); }
```

**After**

```css
.tools {
  margin-inline-start: auto;
  translate: var(--from, 10px) 0; opacity: 0;
  transition: opacity .15s ease-out, translate .2s ease-out;
  transition: opacity .15s ease-out, translate .5s linear(0, .45 15%, 1.08 35%, .97 55%, 1.01 75%, 1);
}
.tools:dir(rtl) { --from: -10px; }
.row:hover .tools, .row:focus-within .tools { translate: 0; opacity: 1; }
@media (hover: none) { .tools { translate: 0; opacity: 1; } }
@media (prefers-reduced-motion: reduce) { .tools { translate: 0; } }
```

**Why:** the group flips in RTL, browsers without `linear()` keep the `ease-out` fallback,
and reduced motion keeps the fade (the state change) without the slide.

## 11. Generic error → words beside the field

**Before:** a red border on the add field and a toast `Error: something went wrong.`

**After:** `Already on the list` in words directly under the field, linked with
`aria-describedby`, the field `aria-invalid="true"`, the user's text kept, the message gone as
soon as they edit.

**Why:** the user learns what happened and what to do, where they are typing.

## 12. Multi-field form: placeholder-as-label → persistent labels

**Before**

```html
<input placeholder="Full name" />
<input placeholder="Phone number (include country code, e.g. +66)" />
<input placeholder="Password (min 12 characters)" />
```

**After**

```html
<label for="name">Full name</label><input id="name" autocomplete="name" />
<label for="phone">Phone</label>
<input id="phone" placeholder="+66 81 234 5678" aria-describedby="phone-hint" autocomplete="tel" />
<small id="phone-hint">Include country code</small>
<label for="pw">Password</label>
<input id="pw" type="password" aria-describedby="pw-hint" autocomplete="new-password" />
<small id="pw-hint">At least 12 characters</small>
```

**Why:** in a multi-field form a placeholder vanishes as soon as the user types, and the user
can no longer tell which field was which; constraints must persist. A placeholder may stay as
an *example*, never as the instruction. (Contrast example 5: one inline field, one job.)

## 13. Unexplained disabled button

**Before:** a greyed-out `[Publish]` with nothing else.
**After:** `[Publish]` greyed out + `Add a title to publish` beside it.

**Why:** disabled with no reason reads as broken.

## 14. Settings wall → common visible, advanced disclosed

**Before:** 18 settings in one long column, each with a two-sentence description.
**After:** the 5 settings most users change stay visible with short labels and essential
hints; the rest sit under `Advanced settings ▸`, each keeping its hint inside the
disclosure.

**Why:** the common path needs no hunting; nothing is deleted, only reordered by frequency.

## 15. Counterexample — "Description" is the user's content

**Before:** an inventory table with columns `SKU · Name · Description · Stock`, and a page
intro "Here you can see all of your products and their descriptions."

**After:** the intro goes (it restates the heading and the table). The **Description column
stays** — it is the user's product data.

**Wrong after** — dropping the Description column because the task said "remove
descriptions".

## 16. Counterexample — "Quotes" are records

**Before:** a sales app's `Quotes` page listing quotation records (customer, amount,
status), headed by a decorative testimonial: *"This tool changed how we sell!" — a happy
customer*.

**After:** the testimonial goes. The quotation records, their notes, and the `Quotes` nav
label stay.

**Why:** "no quotes" refers to decorative quotations, never to business records that happen
to share the word.
