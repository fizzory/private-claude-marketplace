# Plan Markdown content specification (Step 4)

Read this reference before completing `plan.md` in **Step 4** of `planning`.

The `.md` file is the canonical plan — self-contained, portable, renders richly on
GitHub/GitLab and any Mermaid-capable viewer. **No inline HTML/CSS/SVG.**

## Required sections, in order

1. **`# <Plan title>`** — directly below it, keep an appended Rev changelog, one line per
   content revision: `Rev N · YYYY-MM-DD · <what changed>`, starting at Rev 1, newest
   last. Step 2's skeleton is Rev 1; completing the plan in Step 4 adds the next Rev line,
   and so does each later revision. Add no Rev line for research notes or decision rows
   appended during Steps 2–3, step ticks, or run-time log rows. `verify` reports Rev-line
   order; the newest line identifies the content the user is asked to approve. A plan with
   no Rev line yet gets `Rev 1` on its next content revision.
   Below the title and Rev lines, keep a one-line plan-level `Goal:` stating the user's
   intended outcome; reuse it verbatim in Step 6's approval card and every brief.
2. **`## Context`** — the problem, what prompted it, intended outcome. Retain Step 2's
   `## Research notes` directly after it.
3. **`## Use case scenarios`** — actors & triggers; current vs expected behavior; concrete
   scenario walkthroughs labelled `S1`, `S2`, … (real values from research, not
   placeholders); edge cases & assumptions (flag anything unverified). Give this section
   visualization treatment — a Mermaid flowchart/`sequenceDiagram` of
   actor→trigger→outcome, or a current-vs-expected GFM table — so the reviewer can verify
   your understanding at a glance.
4. **`## Approach`** — the recommended design — the most practical and clean solution for
   the requirement, never trading maintainability or reliability for implementation speed —
   with one visualization per significant change/decision realized inline under its owning
   topic.
5. **`## Constitution Check`** — **include only when the constitution resolved in Step 0
   exists** (default `.mentor/constitution.md`, or the file `constitution_path` points
   at). A GFM table with one row per principle: `Principle | Verdict | Notes`, verdict =
   `✅ complies` / `⚠️ deviates` / `➖ N/A`. For every `⚠️`, the Notes cell must either
   point at the plan change that resolves it or record an explicit, justified deviation.
   If a principle can only be honored by amending the constitution, say so and stop short
   of encoding the violation as the plan. A `✅`/`➖` verdict resting on a repo search
   finding nothing names the gitignore-bypassed command it ran (Step 2's `sweep` caveat) —
   a verdict resting on an unqualified `grep -r` is not yet earned.
6. **`## Implementation steps`** — numbered and concrete. Every step carries `Goal:`,
   `Inputs:`, and `Done when:` on `-` bullets under its numbered heading; `verify` fails a
   step with no `Done when:` under it.
   - End each step's `Goal:` with the scenario(s) it serves, e.g. `(serves S1, S3)`.
     During drafting, move a step serving neither a scenario nor a Goal-check clause into
     `## Out of scope`, so the plan contains only work the goal needs.
   - **Keep it small while you write:** if the step count creeps past ~12, move non-core
     **isolated deliverables** into `## Out of scope` (each can become its own plan
     later). A plan's `## Verification` section is never one of those chunks — every topic
     stays with the work it checks.
   - **Never title a step "Verification pass," "Testing," or similar** — that name belongs
     to `## Verification` below, and a step reading as satisfying it invites skipping that
     section's checks at execution time. Name the step for what it builds or fixes
     instead.
   - **A literal command written into a step on a live or shared system must already be
     verified** per Step 2's directive — not transcribed from memory.
   - **A check command must fail loudly.** Prefer a command's own exit status over a
     `|| echo 0` fallback — a real tool failure and a genuine zero then print the same
     output, laundering an error into a passing `Done when:`. A playbook may add its own
     command rules (e.g. the software playbook's pathspec rule).
7. **`## Critical files`** — cite a file this repo's own tooling edits automatically by
   **section heading**, never a line number (a stale line reads as confirmed instead of
   wrong). This applies anywhere in the plan that cites such a file (`## Implementation
   steps` and `## Verification` included).
8. **`## Out of scope`** — name every carve-out so the reviewer sees the boundary, but
   give one a **plan number or slug** only when it resolves on disk (an existing plan
   under `.mentor/plans/`); an invented `feature 0NN` reads as a roadmap promise nothing
   on disk backs.
9. **`## Verification`** — 2–6 single-focus topics, each in this shape:

   ```text
   Topic N — <short title>
     Focus: <the single question this topic answers>
     Checks: <concrete commands to run / evidence to gather>
     Pass when: <observable criteria>
   ```

   Each topic runs after implementation, before the plan is marked `implemented`.
   `Topic N —`, never `Step N —` or a bare numbered item, keeps mentor's step counter from
   mistaking a verification topic for an implementation step. One focus per topic, because
   a gap in one check hides behind a pass in another.
   **This section owns end-to-end proof.** When a behavior can only be shown by exercising
   the whole deliverable (a running system, the full report read cold), write that check
   as a topic here, not into a step's `Done when:` — keep each `Done when:` to a bounded
   check so a step can be ticked as soon as its own change is proven.
10. **`## Playbook`** — one line: the indexed playbook name(s) picked in Step 2, or
    `none`.
11. **`## Goal check`** — the plan's done predicate: one runnable or observable check
    against the real deliverable, falsifiable, never a restatement of the steps
    ("`scripts/check` exits 0", "the brief covers all 5 regions, each with a cited
    source"). Shape it from the constitution's Definition of done and the playbook's
    overlay. The run is done only when a verifier grades it PASS.
    Map each clause of the plan-level `Goal:` line to the part of the Goal check that
    measures it on the real deliverable. Name any clause no check can measure before merge
    (e.g. only the user's own setup can show it) as unmeasured in Step 6's approval and
    log a `review?: needed` row.
12. **`## Decision log`** — one flat table, appended to for the life of the plan:

    ```markdown
    | # | use case | decision | why | evidence | result | review? |
    ```

    `use case` names the `## Use case scenarios` entry the row serves (or `general`).
    `result` is one of `kept` (human answered) · `decided` (agent decided) · `PASS` ·
    `FAIL` (a verifier grade) · `paused` · `resumed` · `failed`. `review?` is `needed` for
    a paused row, a deviation from the plan, a mid-run product call decided by an agent, a
    re-plan, or an unmeasured Goal clause — `optional` otherwise. Append every Step 3
    resolution as it lands; the run appends the rest. The flat table is canonical;
    grouping by use case happens only when rendered for review (Done review).

## Visualization, layout, and quality rules

- **Visualization decision rule (pick exactly ONE idiom per artifact):**
  - Tabular data (field lists, diffs, matrices, before/after values) → **GFM table**.
  - Topology / sequence / state (flows, state machines, ER, dependencies) → **Mermaid**
    fenced block.
  - Spatial/layout fidelity (UI zone wireframes, fixed-width alignment) → **ASCII diagram
    in a code fence**.
  - Callouts / cautions → **GFM alert** (`> [!NOTE]`, `> [!WARNING]`, …).
  - Literal code / payloads → fenced code with a language tag.
- **State vocabulary rule.** When a plan introduces, renames, or re-scopes a named status
  for any entity (`MONITORING → PENDING`, `ACTIVE → TRIGGERED/CANCELLED`), or changes
  which transitions are legal between existing statuses (e.g. a new cascade side-effect),
  render the *transitions*, not just the values: a `stateDiagram-v2` (added/removed edges
  marked) paired with a companion `From · Event/verb · To · Trigger · Cascade` table that
  exposes missing reverse transitions and cascade side-effects. That pairing is
  complementary, not duplication. Skip when no entity has more than one named state, or
  when states are unchanged and only storage moves.
- **Workspace layout rule.** When a plan introduces on-disk structure the reader cannot
  see today (a new state/workspace directory, a sidecar/companion file, a naming scheme
  other paths derive from), render the layout as an **ASCII tree in a code fence** with a
  one-line note per new path saying what writes it. Skip when the change only touches
  existing paths.
- **Anti-duplication:** never restate in prose what a diagram already shows, and never
  show the same thing two ways. Prose next to a diagram is limited to a one-line caption,
  a legend, and the why/insight the diagram cannot encode.
- **Mermaid portability rules:** do NOT set `theme`/`themeVariables`/`%%{init}%%`
  (GitHub/GitLab apply their own); do NOT use `C4Context`/`C4Container` (use
  `flowchart TB` + `subgraph` + `classDef`); keep each diagram small (split dense flows
  into 2–3 focused diagrams); a `;` inside `Note over …: text` truncates the note — use
  `,` or `+`.
- **Generalist-reviewer principle:** write for a generalist, not a domain expert — define
  jargon at first use, state why each step matters, prefer concrete examples. The plan
  must be approvable by someone outside the domain.
- **Verify headline counts before stating them in the plan.** Step 3's evidence rule
  applies to every count the plan states about its own scope (orphan counts, affected-row
  counts, terminal-state counts). Re-derive each one from the real data source when
  drafting rather than carrying a number forward from research recall.
