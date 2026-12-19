# Harvest Automations — Usage proposals, apply recipes, and edge cases

Read this reference when executing **Step 4 (Propose usages)**, **Step 5 (Apply with
safety)**, or handling **Edge cases** in `harvest-automations`.

## Step 4 — Usage cards, multi-select, and scope confirmation {#step-4-proposals}

Runs in **single mode** and per-session **`--review`** mode (project-wide auto mode skips
this step per `references/project-wide.md` Phase B). The user chooses a **usage/workflow**,
never an artifact type.

1. **Print a usage card per opportunity** in chat (Markdown), then **immediately** call
   `AskUserQuestion` in the same turn — never end the turn on the cards alone:

   ```markdown
   ## 1. <usage title>
   **You do:** /deploy-ticket <app> <env>
   **Example:** /deploy-ticket galio prod
   **What happens:**
   1. <end-to-end workflow steps, user-visible>
   **You get:** <outcome / manual work removed>
   **Behind it:** creates `commands/deploy-ticket.md` + `agents/ticket-runner.md` (recurrence x4)
   ```

   Keep "Behind it" as a footnote (paths + recurrence count only); the card sells the usage.

2. **`AskUserQuestion` multi-select**, one option per usage:
   - `label`: short usage handle, 1–3 words / ≤16 chars (e.g. `/deploy-ticket`,
     `env-var sync`); put the full invocation in the description and card.
   - `description`: `<invocation> — <outcome one-liner, <=~80 chars> (creates 2, updates 1)`
     — spell out create vs update counts when a bundle mixes modes.

3. **Zero selection:** if the user selects no usages (or interrupts), report `"nothing
   materialized"`, ledger the session `no-opportunities` (per Single-mode ledgering in Step
   2), and stop — or in per-session `--review` mode, ledger the same way and **continue**
   with the next session. Never re-ask or materialize anything anyway.

4. **Scope confirmation:** ask per accepted **usage**, batched into **one**
   `AskUserQuestion` call (≤4 accepted usages = ≤4 questions, header = usage handle). One
   scope applies to every artifact in the bundle, except settings-based artifacts
   (`permission`, `hook`, `mcp-server`) have **no plugin scope** — if the user picks
   `plugin`, those fall to **project** scope (or **user** outside a git repo), and the
   diff/confirm in Step 5 must state that explicitly.

## Step 5 — Existence check and per-type apply strategies {#step-5-apply}

For each artifact in each accepted (or auto-passing) usage's `artifacts[]`:

1. **Resolve concrete target path** from `artifact_type` + scope (per
   [`../../../references/artifact-catalog.md`](../../../references/artifact-catalog.md)) and
   check existence + sibling names to avoid near-duplicates:

   ```bash
   test -e "<target_path>" && echo "EXISTS -> update" || echo "MISSING -> create"
   ls -1 "$(dirname "<target_path>")" 2>/dev/null   # scan siblings for near-duplicate names
   ```

2. **Apply the per-type strategy** (using the catalog's recipes):

   - **`merge-json`** (hooks, permissions, `mcp-server`, `settings.json` / `.mcp.json`):
     use the **catalog's per-type jq recipe** — array-valued keys (`permissions.allow`,
     hook arrays) require **append + `unique`** (a generic `. * $frag` deep-merge replaces
     arrays and silently drops siblings). Always wrap in this safety envelope — timestamped
     backup first, validate, restore from the **captured** `$bak` path on failure (never a
     `.bak.*` glob):

     ```bash
     target="<settings.json or .mcp.json>"
     [ -e "$target" ] || echo '{}' > "$target"              # create case: jq needs valid input
     bak="$target.bak.$(date +%s)"; cp "$target" "$bak"     # backup FIRST
     jq <catalog recipe for this artifact type> "$target" > "$target.tmp" \
       && jq empty "$target.tmp" \
       && mv "$target.tmp" "$target" \
       || { echo "INVALID JSON — aborting, restoring backup"; rm -f "$target.tmp"; \
            cp "$bak" "$target"; }
     ```

   - **`append-section`** (`CLAUDE.md`, rules, memory): append a new clearly-headed
     Markdown section; never rewrite existing content. For **memory**, create a new memory
     file and add one index line to `MEMORY.md` without editing existing entries.
   - **`whole-file`** (skills, commands, subagents, output styles): on **create**, write
     the templated file; on **update**, `Read` the current file → insert the new
     step/section → write it back.

3. **Update confirmation & partial rejection:**
   - **Single mode / `--review`:** show a diff/summary and ask the user to confirm every
     update before writing. Creates apply directly; each update gets its own diff-confirm.
     If the user rejects one artifact's update, still apply the rest of the bundle, note
     the skipped artifact in the report, and warn that the usage is incomplete if the
     rejected artifact is load-bearing per `role_in_workflow`.
   - **Project-wide auto mode:** no confirmation — an update applies only when it is
     insert-only and not a no-op (`references/project-wide.md` Phase B guards); anything
     else is deferred to the report as a suggestion.

4. **Safety checks:** never invent secrets or credentials (leave as `<PLACEHOLDER>`);
   validate frontmatter so `name` matches the kebab-case directory/file name.

## Edge cases {#edge-cases}

- **Nothing recurring:** if no pattern repeats ≥2×, report `"nothing to harvest (needs >=2
  repeats)"` and create nothing (project-wide ledgers `no-opportunities` and continues).
- **Rewrite-requiring update (auto mode):** never auto-applied; defer to the report as a
  suggestion (re-run with `--review` or single mode to apply with diff-confirm).
- **Per-session agent or apply failure (auto mode):** ledger `error` (re-eligible next run)
  and continue the loop.
- **Headless run (`--headless`):** skip the active session entirely (it is the runner
  itself); cap auto-defaults to Newest 12; never invoke `AskUserQuestion`.
- **Empty project dir / all sessions already harvested:** degrade cleanly to `"analyzing
  the active session only"`.
- **Corrupt / unknown-`schemaVersion` ledger:** move aside to `<ledger>.bak-<ts>` and
  re-initialize fresh (`references/project-wide.md` init check).
- **Cap overflow:** ledger remainders `skipped-cap` and re-offer next run.
- **Concurrent harvest:** `$ledger.lock` aborts a second same-project run (or steals a
  >30-min-stale lock).
- **Idle-but-open second session:** can be ledgered mid-life; if more work happens later,
  re-harvest via the grown-session `jq del` escape hatch (accepted v1 limitation, same as
  `loom:learn`).
- **External transcript (single mode):** a transcript outside `$cfg/projects/` is analyzed
  but never ledgered.
- **Not a git repo:** discovery hashes `pwd`; `project` artifact scope falls back to
  **user** scope (no repo `.claude/`).
- **Settings / MCP merges:** always backup + validate + abort-on-invalid; never
  partial-write.
- **Huge transcripts:** analysis subagent samples by intent-cluster (>~20k lines) and never
  pastes raw transcript content back.
