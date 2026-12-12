# Rationale

Why `interface-design`'s rules are shaped the way they are. `SKILL.md` carries each rule and
one sentence of why; the longer reasoning lives here and is read only when someone edits the
skill or is about to override a rule. Headings are referenced by name.

## Why the skill designs as well as reviews

Until v9.0.0 this skill was `frontend-self-ex-review`: it returned findings and never
touched a file, and a separate design skill was expected to own every visual decision. In
practice the two decisions could not be separated cleanly. Removing a text button is a
content decision and an interaction decision and a visual one at once; a review that could
say "drop the button" but not "make it an icon at the row's end that reveals on focus" left
the hardest half of the work to whoever picked up the findings. The owner asked for one skill
that designs a UX/UI for an app, a website or any interface, held to five principles, and
that still reviews and verifies. The new name says what it does on every surface, not only
the web; the old one described a single mode.

## Why direction C ("reveal on intent")

Four directions were drawn as live samples: everything in place, quiet icons always shown,
reveal on intent, and a hybrid. The owner picked C. It is the only one that meets all five
principles at once: at rest the list shows only content (lowest text, no noise), tools are
icons revealed where the user already is (no text buttons, inline-end), rows separate by a
lift instead of lines (borderless), and the reveal is the motion. Its known weak spot — with
a mouse, nothing shows that a row has actions until you point at it — is why the four
mitigations are mandatory rather than optional.

## Why accessibility outranks the principles

Every principle, pushed to its limit, removes something an assistive-technology user relies
on: lowest text tempts icon controls without names; reveal on intent hides tools from touch
and keyboard; borderless erases control outlines; toasts removed take their screen-reader
announcement with them; motion harms vestibular users. The owner ruled that accessibility
wins every collision, so each principle is written in its *safe form* — the form that
survives the collision — instead of as an ideal with exceptions bolted on later.

## Why hover reveal is an accepted pattern, with conditions

The v8 rules treated any hover-only row action as a task-clarity failure, which would have
flagged direction C on sight. Hover reveal is only harmful when it is the *only* way to find
the tool. With a `:focus-within` reveal (keyboard), a `(hover: none)` default (touch), a
visible entry point per task context (the main task never depends on discovery) and a lift
cue (the row announces it is interactive), every input path finds the tools and the screen
stays calm. So the pattern is accepted when all four are present and a finding when any is
missing; this keeps audits from failing the chosen direction and still catches the real
failure the old rule existed for.

## Why toasts are gone, and what replaced their job

A toast is a message about something that happened elsewhere, shown somewhere else, that
disappears on its own schedule: the user has to notice it, read it, and connect it back to
the action. An inline state — a check beside the saved title, a struck-through row — answers
the same question where the eye already is. But toasts did one job inline icons do not: they
were often announced to screen readers. So the rule that removes toasts also requires a
polite live region, rendered before its first update, for every inline result.

## Why inline undo replaces confirmation for reversible deletes

A confirmation dialog interrupts every delete to guard against the rare mistaken one, and
users learn to click through it. When the deletion can be reversed in the next few seconds,
an in-place undo protects the mistaken case without taxing the intended one. It is not a
substitute when the loss is irreversible or lands on other people: there the dialog's job is
to state scope and consequence before anything happens, and no undo can do that afterwards.
Hence two rules, split by reversibility, and the v8 confirmation rule kept unchanged for the
consequential case. The four-second window is short for keyboard and screen-reader users,
which is why focus moves to the undo control and the timer pauses while the row is focused.

## Why placeholders may name only a single-purpose inline field

The v8 rule banned placeholders as labels outright, because a placeholder vanishes on input
and multi-field forms become unreadable once filled. Direction C's add field is different: it
has one job, it is opened by a control that already named that job, and it is empty only
while the user is about to type. A placeholder there is the lowest-text design that still
works, provided the field keeps an accessible name of its own. Anything with more than one
field, or with a constraint the user must know before typing, keeps the persistent label.

## Why the skill now owns borders, motion and placement

v8 forbade restyling and deferred every visual decision to an external design skill chosen
at runtime. With the principles now owning borderless separation, motion and action
placement, that preflight would load a second authority over the same decisions — and the
design skill active in the owner's sessions when this changed was a marketing-site kit whose
defaults (display type, bold heroes, decorative motion) fight product UI. The preflight was dropped. A project's own design
system still wins on values: its tokens and components supply colours, shadows and
durations, and the principles decide structure and behaviour.

## Why modern-web-guidance is required on the HTML/CSS/JS stack

The mechanics this skill uses — `@starting-style`, `linear()` easing, `transition-behavior:
allow-discrete`, `:focus-within`, `(hover: none)`, `:dir()` — are recent platform features
whose fallbacks and gotchas move faster than any model's training data. The owner made the
guidance skill a requirement for every surface built on HTML/CSS/JS (web, PWA, Electron,
Tauri, Capacitor, webviews), so design, refactor and verify stop when it is missing. Audit only reads,
so it notes the gap and continues; native, CLI and chat surfaces do not use those APIs and
skip it. Inside an approved mentor run the stop becomes a recorded gap, because mentor's
core concept forbids blocking a run on the human.

## Why refactor is its own mode

v8 read "fix it" and "clean it up" as an audit, because the skill could not edit. Once it
could design, a rework of an existing screen sat awkwardly in design mode: a new screen has
no behaviour to preserve, while an existing one has handlers, data, locale entries and users
who rely on it. The owner named three use cases — design, review, refactor — and asked that
all three apply the same principles. Refactor therefore starts from an audit of the named
surfaces, applies only the findings confined to them, and leaves anything touching routing,
data, rules, permissions, navigation or a shared component as *needs a plan*, so a refactor
can never quietly become a redesign of the product. Keeping one principle set and one pair of
references for every mode is what makes the results consistent: what an audit flags is what a
refactor changes, and what design builds is what an audit passes.

## Why the edit modes write real source and never mockups

A standalone mockup file drifts from the product the moment it is written, and a second
place to look at "the design" is exactly the kind of extra artefact this skill argues
against in the UI itself. The project's real UI source is the design. When the owner wants
mockups to look at and comment on, that is a review page, and `previewing` already builds
those. Before a mentor plan is approved, planning and previewing own the stage, so the edit
modes return a spec instead of editing.

## Why the conflict order changed

v8's order was safety/accessibility, task clarity, less copy, visual minimalism. "Less copy"
was one of five principles the owner now holds, so the third rank became the five principles
together, still below task clarity: a principle never justifies a screen the user cannot
operate. The one deliberate carve-out is hover reveal with all four mitigations, which is
named in the order itself so an audit does not have to argue it each time.
