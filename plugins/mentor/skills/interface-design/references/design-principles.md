# Design principles — concrete mechanics

How the five principles in `SKILL.md` become an interface ("reveal on intent"). The values
below (shadows, durations, colours, radii) are defaults, which a design system's tokens replace
(`SKILL.md` → *Step 2 — Establish the task*). On an
HTML/CSS/JS stack, confirm each pattern against modern-web-guidance (search → retrieve) before
writing it — the snippets show the shape, the guides carry the current fallbacks.

## Contents

1. Calm at rest, reveal on intent
2. In place: the trigger grows into the field
3. Elevation, not lines
4. Action groups at the inline-end
5. Motion: tokens, fallbacks, reduced motion
6. Feedback without toasts
7. Errors as words
8. Logical properties and RTL
9. Beyond the web

---

## 1. Calm at rest, reveal on intent

At rest a list shows content only. Row tools appear when the pointer or keyboard focus
arrives, and are simply visible on touch.

```css
.row .tools { opacity: 0; }
.row:hover .tools,
.row:focus-within .tools { opacity: 1; }          /* keyboard reaches them too */
@media (hover: none) { .row .tools { opacity: 1; } } /* touch: no hover, so always shown */
```

The four mitigations that make this an accepted pattern are defined in `SKILL.md` →
*Conflict order*: the snippet above covers the `:focus-within` reveal and the `(hover: none)`
default, the header's `+` (§2) is the entry point, and the row's lift (§3) is the cue.

Use `opacity` (and a short `translate`), not `display: none` or `visibility: hidden`, for the
rest state, so the tools stay in the tab order and `:focus-within` can reveal them. Hidden
tools still occupy their space, so the row never reflows when they appear.

## 2. In place: the trigger grows into the field

- **Add**: the header's `+` is replaced by a field that grows out of it — `transform-origin`
  on the trigger's side, `scale` from narrow to full in the spring easing (§5). On open, focus
  moves into the field. Enter adds; Esc or the field's × closes it and **returns focus to the
  `+`**, which must exist again by then (re-render it before focusing, or keep it mounted and
  hidden while the field is open).
- **The field's name**: its placeholder (`New task`) may be the visible name because it is a
  single-purpose inline field opened by a control that already named it; it still carries its
  own accessible name (`aria-label="New task"`).
- **Edit titles in place**: render the title as a text input styled as text. A faint tint on
  hover and focus (`:hover:not(:focus)`) signals editability; under `@media (hover: none)` the
  tint shows at rest, so touch users see the title is editable. Enter commits and blurs, Esc
  restores the value from focus time, a blank commit restores the previous value, and a
  successful change shows the inline saved state (§6).
- **No modal for one field.** A dialog for a single value is a text button plus a context
  switch; grow the field in place instead.

## 3. Elevation, not lines

- **No container borders, no dividers.** Separate rows with `gap`, surfaces with a background
  tint and an ambient shadow.
- **The pointed or focused row lifts**: a soft two-layer shadow on `:hover` and
  `:focus-within`, with a 1px upward `translate` only when motion is allowed.

  ```css
  .row:hover, .row:focus-within {
    box-shadow: 0 1px 2px rgb(23 23 26 / .05), 0 8px 22px rgb(23 23 26 / .09);
  }
  ```
- **Control outlines are not container borders.** A checkbox ring, a radio ring, a focus ring
  and an input's boundary in a form keep **3:1** contrast against their background (WCAG 1.4.11
  non-text contrast); never thin them away for a borderless look.
- **Focus stays visible**: `:focus-visible { outline: 2px solid <accent>; outline-offset: 2px }`.
- **Forced colours**: Windows high-contrast mode drops `box-shadow` and background tints, so
  borderless rows and fields vanish there. Give them a transparent outline, which the mode
  paints in a system colour:

  ```css
  .row, .field { outline: 1px solid transparent; }
  ```

## 4. Action groups at the inline-end

- **Header**: title first, its action group at the top inline-end; secondary tools before the
  main action, so the main action sits at the outer edge (`Filter`, then `+`).
- **Rows**: content first (checkbox, title), row tools at the row's inline-end.
- **Layout**: `display: flex` with the title `flex: 1`, or `margin-inline-start: auto` on the
  group. Flex order follows the writing direction, so `dir="rtl"` moves the group to the left
  with no extra rule.
- **Touch targets**: icon controls at least 40–44 CSS px square; the visual glyph can be 20px
  inside a larger hit area.

## 5. Motion: tokens, fallbacks, reduced motion

| Token | Value (default) | Use |
|---|---|---|
| fast | 150 ms `ease-out` | colour, background, opacity |
| move (fallback) | 200 ms `ease-out` | the same movement for browsers without `linear()` |
| spring | 500–600 ms `linear(0, .45 15%, 1.08 35%, .97 55%, 1.01 75%, 1)` | tools sliding in, the field growing, a row lifting |

- **Fallback first.** Declare the `ease-out` transition, then the spring. A browser without
  `linear()` drops the second declaration as invalid and keeps the first.

  ```css
  .tools {
    transition: opacity .15s ease-out, translate .2s ease-out;
    transition: opacity .15s ease-out, translate .5s linear(0, .45 15%, 1.08 35%, .97 55%, 1.01 75%, 1);
  }
  ```
- **Entry with `@starting-style`**: new rows fade and rise in; the add field starts at
  `opacity: 0` (and, with motion allowed, `scale: .12 1`). Animate `display` with
  `transition-behavior: allow-discrete` when toggling `hidden`.
- **Tools slide in from the inline-end** (`translate: 10px 0` → `0` in LTR; mirrored in RTL,
  §8).
- **Animate only `opacity`, `translate`, `scale`, `rotate`, colours and the lift's
  `box-shadow`** (or fade a pseudo-element's shadow by `opacity`) — never animate layout
  (`width`, `height`, `top`, `margin`).
- **Reduced motion**: put movement inside `@media (prefers-reduced-motion: no-preference)` or
  neutralise it under `reduce`. What remains is fades and colour transitions; the state
  change itself always happens. Gate press feedback too — an `:active { scale: .92 }` is
  movement.

  ```css
  @media (prefers-reduced-motion: reduce) {
    .tools { translate: 0; }
    .ib:active, .ck:active { scale: none; }
  }
  ```

## 6. Feedback without toasts

- **Saved**: a small check appears beside the edited title for ~1.5 s (spring "pop" when
  motion is allowed).
- **Deleted (reversible)**: the row fades to ~40% and its title strikes through; its tools are
  replaced by an undo icon named for its row (`aria-label="Undo delete Write release notes"`)
  for about four seconds, then the row
  leaves. Undo restores it in place.
  - Move focus to the undo control when it replaces the focused delete button.
  - Pause the timer while the row is hovered or focused; resume on leave.
  - When the row finally leaves, if focus is inside it or would fall to `<body>`, move focus to
    the next row (else the previous one, else the header's `+`); never pull focus from where the
    user has gone since.
- **Announce every inline result** through a polite live region rendered before its first
  update — mounted with the surface (or the app shell), never inserted together with the
  message — a visually hidden `<div role="status">` updated with text such as
  `Saved` or `Deleted "Write release notes". Undo available.`. An inline icon alone is silent
  to a screen reader.

## 7. Errors as words

- The message sits beside the field it is about ("Already on the list"), in words, with a
  recovery when one exists; colour and an icon only reinforce it.
- Tie it to the field: `aria-invalid="true"` and `aria-describedby` pointing at the message;
  announce it (`role="alert"` on the message, or the live region).
- Keep the user's input; clear the error as soon as they edit.
- The field's tint may change to the error colour; the text carries the meaning.

## 8. Logical properties and RTL

Write layout in logical properties so `dir="rtl"` flips it without a second stylesheet.

| Physical | Logical |
|---|---|
| `padding-left` / `padding-right` | `padding-inline-start` / `padding-inline-end` |
| `margin-left: auto` | `margin-inline-start: auto` |
| `left` / `right` | `inset-inline-start` / `inset-inline-end` |
| `text-align: left` | `text-align: start` |
| `border-top-left-radius` | `border-start-start-radius` |

Some properties have no logical form — `transform-origin`, `translate`, `background-position`
— so mirror them under `:dir(rtl)`, or drive them with a sign variable:

```css
.field { transform-origin: right center; }
.field:dir(rtl) { transform-origin: left center; }
.tools { --from: 10px; translate: var(--from) 0; }
.tools:dir(rtl) { --from: -10px; }
```

Directional glyphs (undo, back, chevrons) mirror in RTL; checkmarks, `+` and × do not.

## 9. Beyond the web

Native, CLI and chat surfaces skip modern-web-guidance and translate the same principles:

- **Native apps** (SwiftUI, Jetpack Compose, UIKit, Android views): platform accessibility
  labels on every icon control; swipe actions or a visible row affordance as the touch default
  for hover-revealed tools; `leading`/`trailing` (start/end) instead of left/right; honour the
  platform's reduce-motion setting; in-place undo instead of an alert for reversible deletes.
- **CLI**: quiet on success, one updating status line instead of log spam, errors that name
  the problem and the fix, no meaning carried by colour alone, `--quiet`/`--json` for scripts.
- **Chat surfaces**: the result first, no filler or sign-offs, one message per outcome, and
  action buttons named by verb + object.
