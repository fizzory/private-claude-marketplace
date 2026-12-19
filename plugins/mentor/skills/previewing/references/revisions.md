# Re-preview on revision (§7)

Read this reference when regenerating a plan's existing `review.html` after a plan edit or
a catch-up stamp mismatch.

## When this runs (plan subjects that have a `review.html`)

- Any turn that changed `plan.md` content, whoever changed it: `previewing` §6's question
  loop, `planning`, or a plain edit in chat (on Claude Code, mentor's `plan-open.sh` hook
  reminds you after a Write or Edit of the plan).
- The catch-up check at the start of every `previewing` run.

Step progress marks (`✅` ticks) and `.state.json` are not plan changes. Run it **once per
turn, after the last plan edit**, not after each edit.

## The stamp

```bash
plan="$state_dir/plans/<slug>/plan.md"
plan_sha="$(sed 's/ *✅//g' "$plan" | { sha256sum 2>/dev/null || shasum -a 256; } | cut -d' ' -f1)"
page_sha="$(sed -n 's/.*name="mentor-plan-sha256" content="\([0-9a-f]*\)".*/\1/p' "$review_dir/review.html" | head -1)"
[ "$plan_sha" = "$page_sha" ] && echo "page current" || echo "page stale"
```

The stamp drops `✅` marks, so ticking a step never makes a page stale.
`assemble.sh` writes it into `<meta name="mentor-plan-sha256">` and the title line from
`_plan.md`.

## Regenerate only what changed

1. `diff <(sed 's/ *✅//g' "$review_dir/_plan.md") <(sed 's/ *✅//g' "$plan")` shows the
   changed plan text; with no `_plan.md`, treat every section as changed.
2. Map changed plan sections to parts through `_ids.md`: each card's `plan:` list, the
   `## Sections` lines and each flow's line under `## Flows` (`grep -n` the changed
   section names, then `md-slice.sh section` the cards it hits). Re-run the §1 inventory
   for affected scenarios: append new cards, hops, variants, flows and questions, move
   vanished ones to `retired:`, and keep every existing id.
3. Rewrite those hop files and diagram parts (§3) and delete the parts of anything
   retired. A changed decision log or question list needs no part: `assemble.sh` rebuilds
   To review.
4. When a revision replaces a term, grep the rewritten parts for the old term and account
   for each hit.
5. Copy the plan to `_plan.md`, assemble and check (§4).
