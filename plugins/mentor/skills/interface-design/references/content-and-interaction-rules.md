# Content and interaction rules

The decision rules behind every run in every mode. Read the whole file once per run; it is
short on purpose. The visual mechanics that carry these rules out (CSS, timings,
fallbacks) live in [`design-principles.md`](design-principles.md).

## Contents

1. Classify copy by purpose
2. Content decision table
3. Interaction rules
4. States checklist
5. What to preserve
6. Red flags

---

## 1. Classify copy by purpose

Ask one question of every visible string: **what would a user lose if it vanished?**

| Class | Test | Default treatment |
|---|---|---|
| **Essential** | Without it the user cannot act, act correctly, or understand the result (labels, constraints, units, status, errors, consequences) | Keep. Shorten only if meaning survives intact. |
| **Redundant** | It restates a heading, a control's name, or what the layout already shows ("This page shows your projects" above a Projects list) | Remove. If removing it leaves the screen unclear, fix the label or layout instead. |
| **Decorative** | It carries no task information (slogans, inspirational quotes, generic welcomes, promotional banners) | Remove from in-app workflows unless an explicit product requirement needs it. |
| **Contextual help** | Useful to some users some of the time (how a setting works, why a field is asked for) | Keep, but reveal on demand (inline disclosure, help link) when it crowds the main task. Never hide it if it is needed to complete the common path. |
| **Content** | It is the user's data or the task's subject (a product description, a quotation record, a comment, a document excerpt) | Out of scope. Never edit or remove. |

The classification is about **purpose, not form**. Never decide by element name, string
length, or keyword:

- A column named **Description** on an inventory table is *content*.
- A **Quotes** nav item in a sales app is a list of *business quotation records* — content.
- A testimonial `<blockquote>` on a dashboard is *decorative*.
- A two-word hint "PDF, PNG · max 10 MB" is *essential*.
- A long paragraph explaining what deleting a workspace destroys is *essential* — shorten
  it, keep every consequence.

When you cannot tell what a string is for, keep it and say so.

## 2. Content decision table

| Content | Treatment |
|---|---|
| Decorative quotes, slogans, promotional banners, generic welcome paragraphs | Remove from in-app workflows unless an explicit product requirement needs them. |
| Standalone descriptions that repeat a heading, control name, or obvious action | Remove. Improve the layout or control instead of adding another explanation. |
| Navigation labels, field labels, concise headings, specific action labels | Preserve or clarify. An icon may stand in for visible action text only where its meaning is unmistakable in context and it carries an accessible name (§3). |
| Transient notices — toasts, snackbars, "Saved successfully!" banners | Replace with an inline state change at the place of the action, announced through a polite live region. An event with no on-screen home (sync lost, a background export finished) gets a persistent status in a fixed region such as the header, not a popup. |
| Validation, status, units, constraints, consequential warnings, error recovery | Keep what users need at the moment they need it, as words. Shorten without changing meaning. |
| Advanced settings and optional explanations | Reveal on demand. Never hide essential information or common actions. |
| User-authored content, task data, document quotations, product descriptions, quotation records | Preserve. |

## 3. Interaction rules

**The next action is findable without reading.** Use order, grouping, placement at the
inline-end, and familiar controls. Aim for one dominant main action **per task context** — a
list header, a form, a dialog — not one per screen. When it needs more weight, use the design
system's emphasis variant (accent colour, filled control), never a second explanation.

**Names say the outcome.** Visible labels and accessible names alike are verb + object:
`Create project`, `Upload file`, `Delete workspace`. Avoid `Go`, `Submit`, `OK`, `Get started`,
`Continue` when a precise name fits. Repeated buttons and checkboxes in a list carry names
that identify their row (`Delete Write release notes`, not five buttons named `Delete`); an
editable title field is already identified by its value. A dialog's confirm
button repeats the action (`Delete 3 files`), not `Yes`.

**Icon controls replace text buttons where the meaning is unmistakable.** Allowed for any
action — the main one included — when the context leaves one obvious reading (a `+` in a list's
header adds to that list; a trash can on a row deletes that row; × closes the field it sits
in) **and** it has an accessible name (`aria-label` or visually hidden text). Use a visible
label instead when the glyph could mean several things in that context (a toolbar with
several add targets, an unfamiliar or product-specific glyph). An icon without an accessible
name is always a finding.

**Act in place.** A field grows out of the control that opens it; a title edits where it is
shown, with an editability cue on hover and focus, and at rest under `(hover: none)` (keys and
blank commits:
[`design-principles.md`](design-principles.md) → *In place: the trigger grows into the field*).
Opening an in-place field moves focus into it; closing it returns focus to its trigger.

**Routine actions stay reachable.** Do not move core functionality into an overflow menu to
make a screen look cleaner. Revealing routine row tools on hover is allowed only with all four
mitigations stated in `SKILL.md` → *Conflict order* (mechanics:
[`design-principles.md`](design-principles.md) → *Calm at rest, reveal on intent*); missing any
one is a finding.

**A placeholder is the visible name only for a single-purpose inline field** — one field, one
job, opened from a control that already named it (the `New task` field the `+` grows into) —
and that field still has its own accessible name. Multi-field forms and any field with a
constraint (format, length, range, required-ness that is not obvious) keep persistent visible
labels, and the constraint stays visible text. A placeholder may otherwise appear only as an
example value.

**Tooltips and hover never carry essential information.** A tooltip is invisible to touch
and often to keyboard users; a hover-revealed control is fine (above), a hover-only fact is not.

**Feedback without noise.** Show a result where it happened: an inline check after a save, a
struck-through row after a delete, the new item appearing in the list. Announce it through a
polite live region (`role="status"`) so screen-reader users get what the toast used to tell
them. No toasts or banners for routine results.

**Errors are words beside the field.** Say what happened and how to recover ("Already on the
list", "Couldn't upload — file is over 10 MB. Choose a smaller file."), tie the message to the
field (`aria-describedby`, `aria-invalid`), and announce it. Never an icon or colour alone.

**Disabled explains itself** when the reason is not obvious: a short inline reason ("Add a
payment method to upgrade") or an enabled control that explains on activation.

**Progressive disclosure for the uncommon.** Advanced settings collapse behind a clearly
named disclosure; the settings most users change stay visible. Normal task completion must
never require discovering a hidden menu.

**Destructive actions: undo for reversible, confirmation for consequential.**
- **Reversible** (a row the user can restore in the next seconds): delete at once and show an
  in-place undo instead of a confirmation dialog; the fade, timer, focus moves, pause and
  announcement are in [`design-principles.md`](design-principles.md) → *Feedback without toasts*.
- **Irreversible or consequential** (data other people lose, anything that cannot be
  restored, money, access): keep or add a confirmation that names *what* is affected (which
  workspace, how many items), *what is lost*, and that it cannot be undone; the confirm
  control repeats the action. Shorten the prose; keep every fact.

## 4. States checklist

For each designed, changed or reviewed surface, check that the states which can occur are
designed:

- **Loading / progress** — the user knows something is happening (and for long work, how far)
- **Empty** — says what's missing and offers the action that fills it
- **Success** — the result is visible in place, and announced
- **Error** — what happened + how to recover, beside the field
- **Disabled** — why, when not obvious
- **Permission-restricted** — what the user can't do and who can, instead of a silently
  missing control

Only flag a missing state when that state can actually occur.

## 5. What to preserve

- Semantic elements (`button`, `a`, `label`, headings, lists, tables), keyboard operation,
  visible focus, readable contrast (text 4.5:1, control outlines and focus rings 3:1),
  adequate touch targets.
- The design system's tokens and components (they supply the values — `SKILL.md` →
  *Step 2 — Establish the task*). Where the system draws
  container borders, propose the borderless change as a token or variant, not a one-off
  override.
- Product terminology, language, and i18n structure — when strings live in locale files,
  name the entries to change in every language present.
- Business rules, data, user-authored content, and behaviour.
- Sorting, filtering, and context on operational tables — they are task-critical even when
  they are visually busy.

## 6. Red flags

Stop and reconsider if a design or change:

- has an icon control without an accessible name, or with an ambiguous meaning in its context;
- reveals routine tools on hover without `:focus-within`, the `(hover: none)` default, an
  entry point, or a lift cue;
- uses a placeholder as a field's only accessible name, or as the visible name in a
  multi-field form or on a constrained field;
- moves a constraint (file types, length limits, formats) into a tooltip, a placeholder, or
  an error message the user only sees after failing;
- hides a routine action in an overflow menu;
- deletes a field, column, or section because its name was "description" or "quote";
- removes consequences from a confirmation, or swaps an irreversible action's confirmation
  for an undo;
- reports a routine result in a toast or banner, or shows an inline state that is never
  announced;
- loses focus to the page when a control is swapped or removed in place;
- adds a container border or divider where space or elevation would separate — or drops a
  control's own outline below 3:1;
- animates without an `ease-out` fallback or reduced-motion handling, or lets reduced motion
  remove the state change itself;
- uses physical left/right properties where logical ones belong;
- adds a hero, slogan, or onboarding paragraph to explain what the layout should;
- reports success with "the screen is now 60% shorter" as the evidence.
