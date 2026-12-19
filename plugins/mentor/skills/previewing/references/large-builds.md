# Large builds

Read this only when `SKILL.md` §1 picks the large path: 30 frames or more, or a plan that does not name every
hop's surface and code chain. The small path never loads it. Everything here produces the same parts
(`page-contract.md` §1) that the small path writes, then returns to `SKILL.md` §4 to assemble and check.

Contents: Trace worker · Workers and waves · Packing and briefs · Self-check and recount · Resume ·
Reads by heading

## Trace worker

Start **one** read-only trace worker before any other worker when the plan does not name a hop's surface or
its chain, because tracing a six-surface plan in the main thread fills its context before drawing starts. Its
brief carries the source pack, the scenario list, the section plan, the existing `_ids.md` if any, and
`surface-mockup-contract.md` §1–§4 and `surface-catalog.md` §2 by path; it may write only `_trace.md` and
`_ids.md`.

- It writes its evidence to `_trace.md` (each scenario's hops with `guard=`, every `via=` value with its
  writer, `found=`, a family and primitive per surface, the five-question facts for a new surface, all as
  `file:symbol`) and drafts `_ids.md` from it, appending to an existing file and never renumbering.
- It returns the two paths, `Self-check: scenarios=N cards=N hops=N via-values=N writers=N untraced=N
  new-surfaces=N flows=N pixels=N`, and one line per item: `ASK:` a new surface whose perceiver or producer is
  open, `QUESTION:` a plan link the code contradicts, `SPLIT:` a card split at a cap.
- The main thread **never reads `_trace.md`**, nor contract §1–§3 or the catalog, which the worker applied. It
  reads `_ids.md`, asks each `ASK:`, adds each `QUESTION:` under `## Questions`, edits `_ids.md` for the
  answers, and the ids are pinned. A plan traced in the main thread, or read back from a trace file and
  retyped as ids, filled its context before any cells worker ran.
- Serial fallback: trace in the main thread and write `_ids.md` directly, with no `_trace.md`.

## Workers and waves

Use workers when the host supports delegation and the user has not restricted it (for example
`.mentor/config.json` `dispatch: verify-only`); otherwise the main thread writes the same parts in the same
order, one at a time, and says so.

- **Cells workers** write the hop files and one style file each, packed below. Each brief carries the token
  `mentor:frontend-mockup`.
- **One diagrams worker** writes `30-architecture.html`, every `40-seq-<k>.html` and `50-data.html` with
  [diagrams.md](diagrams.md)'s renderer, profile ("do not re-ask") and delta brief, so diagram-design's text stays out of the
  main thread.
- Launch every independent worker in the first wave, up to twelve cells workers; leftover slices go in a
  second wave.
- **Every brief names the only paths its worker may write, and ends with the delivery rule:** "Write only
  <those paths>, under `$review_dir`. Do not publish. Return only the file paths, a `Self-check:` line and any
  GAPS list, never the HTML." A trace worker once left a copy of its file in the plan's folder.

## Packing and briefs

| Group | Primitives | Sources loaded |
|---|---|---|
| screen | P1, with nested in-app P6 | tokens, components, i18n, the pinned framework |
| text | P2, P11 | CLI and IaC code, goldens, flag definitions |
| conversation | P3, P4, P8, with nested P7 tool calls | bot, MCP and IVR builders, tool descriptions, error wrappers |
| payload | P5, push or OS P6, standalone P7, P9, P10, Spec card | templates, protos, builders, renderers |

- **Frames.** F is the count `SKILL.md` §1 "Pick the path" makes. For packing only, a frame that embeds a full template or `srcdoc` counts as one frame per 4 KB of its markup.
- **Packing.** Pack card-by-group slices into workers of at most **30 frames**, filling one before opening the
  next. A slice over 30 frames splits between hops, since each hop file has exactly one writer.
- **Style files.** Each worker writes one `001-style-<group>-w<n>.html`, named for the first group it holds,
  numbered after the highest `w<n>` already in `_parts/20-scenarios/`, so no two workers write one file.

**A cells-worker brief carries:**

1. the token `mentor:frontend-mockup` and `surface-mockup-contract.md`'s path;
2. the `surface-catalog.md` headings for its own primitives, and §3;
3. the `_ids.md` path and the card and hop ids it owns; the worker reads its entries and the plan sections
   they cite from the file;
4. the `emit=` and `render=` paths, and the `cdn:` pins;
5. for the screen group, the component, token and font file paths found in research, and any design
   principles or visual quality bar the plan states;
6. the output paths, and: "Read the real sources yourself; invent nothing; mark every change with one
   `data-d`; write each hop file in one Write." The brief then ends with the delivery rule.

## Self-check and recount

Each cells worker returns named fields, so an absence shows:

```text
Self-check: hops=N frames=N add=N del=N chg=N untraced=N unspecified=N illus=N pixels=N captured=N no-capture=N js=0 ids-prefixed=yes tags-balanced=yes
GAPS:
- S4 h2 after: the header emoji for WAITING is left open
```

The diagrams worker returns `diagrams=N dd=N groups=N ids-prefixed=yes`, where `dd` counts `<svg class="dd">`
and must equal `diagrams`.

The main thread recounts each worker's files with `grep -o`, never `grep -c`, which counts lines and
undercounts two marks on one line, and compares with the Self-check:

```bash
for m in 'data-d="add"' 'data-d="del"' 'data-d="chg"' 'data-gap="untraced"' 'data-gap="unspecified"' 'data-pv="illus"' '<script'; do
  printf '%s %s\n' "$m" "$(cat "${files[@]}" | grep -o "$m" | wc -l | tr -d ' ')"
done
```

Marks inside a `srcdoc` are escaped (`data-d=&quot;add&quot;`); count those with the escaped pattern too. A
mismatch, a missing field, `dd` below `diagrams`, `captured` plus `no-capture` below `pixels`, or any `<script`
reruns that worker once, naming the defect. Each part that passes gets one line in `_built.md`:
`<path under _parts> sha=<first 12 hex of its sha256> <the Self-check>`, with the worker's GAPS items indented
under it; a regenerated part adds a new line, and the last line for a path counts. Each GAPS item that leaves a
detail open becomes a line under `## Questions` in `_ids.md`. Do not re-read part bodies to re-verify what a
Self-check reports: that drags HTML into the main thread for nothing.

## Resume

A build that stops before assembly resumes from `_built.md`: when `_ids.md` exists but `review.html` does not,
and the subject is not a plan or `_plan.md` still matches the plan's stamp, keep the pinned ids and the
renderer, list every part `_ids.md` calls for (each card's hop files, each flow, the architecture and data
parts), keep those `_built.md` lists with a matching hash, and write all the others in the next wave. If the
plan changed, first run [revisions.md](revisions.md) → "Regenerate only what changed" steps 1–2 against `_plan.md`, copy the plan to `_plan.md` once the ids are
pinned again, and delete the retired parts. Comparing `_built.md` with the disk alone misses a part that was
never written, and regenerating finished ones repeats the costliest part of a build.

## Reads by heading

`plan.md`, `_plan.md` and `_ids.md` outgrow what a context can reload after every compaction. Read one whole
only to pin the ids (a re-run's or revision's redraft is a new pin). Otherwise use
`bash "$scripts/md-slice.sh" index <file>`, then `section <file> '<ERE>'…` (`'^S4( |$)'` for card S4 without
S4a) and `rows <file> 3 5-7` for decision-log rows; list every card and hop id with
`grep -noE '^(### S[0-9]+[a-z]*|- h[0-9]+ · [^ ]+)' _ids.md`. After a compaction, reload the index and only the
sections the current step needs. Why: `rationale.md` → "Main-thread reads by heading, and twelve cells workers
per wave".
