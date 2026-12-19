# Antigravity adapter

Antigravity discovers the native plugin manifest at `.antigravity-plugin/plugin.json`,
the eight portable skills under `skills/`, and the native lifecycle hooks at the plugin
root (`hooks.json`), which delegate through `adapters/antigravity/hook-adapter.sh` to
Mentor's five rostered hook scripts (`plan-reattach.sh`, `plan-gate.sh`, `plan-open.sh`,
`prompt-advisories.sh`, and `plan-continue.sh`).

## Native hooks and honest host differences

`hooks.json` maps Antigravity's camelCase protojson events onto Mentor's five hooks:

| Antigravity event | Matcher | Underlying Mentor hook | Notes |
|---|---|---|---|
| `SessionStart` | _(flat)_ | `hooks/plan-reattach.sh` | Injects re-attachment context via `injectSteps[].systemMessage`. |
| `PreToolUse` | `write_file\|edit_file\|write_to_file\|replace_file_content\|multi_replace_file_content` | `hooks/plan-gate.sh` | Blocks with exit `0` + `{"decision":"deny","reason":"..."}`. Antigravity user/workspace hooks fail open on runtime errors (missing `jq`, timeout, invalid JSON), unlike Claude Code's fail-closed `exit 2`. |
| `PostToolUse` | `write_file\|edit_file\|write_to_file\|replace_file_content\|multi_replace_file_content` | `hooks/plan-open.sh` | Records `plan_sha256` via `record-write` and auto-opens on first write. Native Antigravity `PostToolUse` has no `additionalContext` channel (only `{}` or `overwriteResult`), so the review-page regeneration reminder stays advisory in skill prose instead of overwriting tool output. |
| `PreInvocation` | _(flat)_ | `hooks/prompt-advisories.sh` | Debounced to `invocationNum == 0` so turn-level plan pointer and planning-intent nudges fire once per user turn. |
| `Stop` | _(flat)_ | `hooks/plan-continue.sh` | Continues via `{"decision":"continue","reason":"..."}` on normal `NO_TOOL_CALL` completion when `fullyIdle` is `true`; permits background tasks when `fullyIdle` is `false` and never loops on `USER_CANCELED` or `ERROR`. |

Antigravity has no plugin slash-command facades (`commands/` is ignored); invoke skills
directly via `/<skill-name>` (or `/mentor:<skill-name>`) or natural language. Use
`ask_question` when available for structured choices, and `invoke_subagent` for fresh
independent verifiers and parallel reviewers.

## Shared run contract

One Antigravity conversation owns each live plan across linked worktrees using
`ANTIGRAVITY_CONVERSATION_ID` (which `plan-state.sh`, `begin-plan.sh`, and
`approve-plan.sh` read automatically when `CLAUDE_CODE_SESSION_ID` is unset). Take over
a live claim only at the user's direction after the prior session has paused, via
`plan-state.sh begin-run <slug> --takeover`.

Resolve every needed role through planning's
[Role resolution](../../skills/planning/SKILL.md#decision-maker), using an explicit
session mapping first and otherwise an agent's described purpose (`invoke_subagent`, or
serial execution with labelled `Grading: self-graded` verdicts when delegation is
unavailable). Every brief opens with the plan-level `Goal:`. The full run directive lives
in [After Proceed](../../skills/planning/SKILL.md#implement).

The step order is save `verdicts/step-N.md` → PASS row → `record-write` → tick.
A new tick makes a point-in-time read of the latest saved PASS. Released verdict paths,
optional headers, and historical tick idempotency remain supported; see the
[verifier contract](../../skills/planning/references/verifier-contract.md).
For output reuse, follow the verifier contract's
[Evidence reuse](../../skills/planning/references/verifier-contract.md#evidence-reuse) section.

Read [principles](../../skills/planning/references/principles.md) at planning's named
decision points and selected playbooks' optional Run rules before starting or resuming.
Rationale is editing-only, read when editing or considering an override.

## Planning playbooks

Planning reads the [playbook index](../../skills/planning/references/playbooks.md)
and the references matching the requested plan deliverable:
[software-change](../../skills/planning/references/playbooks/software-change.md),
[investigation](../../skills/planning/references/playbooks/investigation.md),
[hillclimb](../../skills/planning/references/playbooks/hillclimb.md),
[prototype](../../skills/planning/references/playbooks/prototype.md) and
[deployment](../../skills/planning/references/playbooks/deployment.md).
Each fills the five required overlay slots and also supplies optional Run rules.
Each keeps its own Host portability fallback.
These are references within planning; Mentor still exposes eight public skills (the
retrospective among them) and needs no slash-command facade to read them.

## Retrospective evidence

Host-specific lookup details for the
[retrospective skill](../../skills/retrospective/SKILL.md). The skill's prose stays
host-neutral; these are the Antigravity facts the evidence graph relies on.

### Identity

- Native id variable: `ANTIGRAVITY_CONVERSATION_ID` (with
  `ANTIGRAVITY_ROOT_CONVERSATION_ID` for root linkage from subagents). Verify that
  `<appDataDir>/brain/<conversation-id>/.system_generated/logs/transcript.jsonl` exists
  and is non-empty before trusting it.
- Resolution order: explicit conversation id/path argument →
  `ANTIGRAVITY_CONVERSATION_ID` verified against its transcript file → unique cwd +
  opening-prompt match → **partial**. Never pick the newest file.

### Store root and layout

- Root: `${ANTIGRAVITY_APP_DATA_DIR:-~/.gemini/antigravity}`, overridden by
  `--antigravity-dir`. An unavailable explicit root reports `partial`; it never falls
  back to the real store.
- Transcript path:
  `<root>/brain/<conversation-id>/.system_generated/logs/transcript.jsonl` (compact) and
  `transcript_full.jsonl` (read specific lines from `transcript_full.jsonl` only when
  `truncated_fields` is present and a citation needs the untruncated span).

### Continuation, compaction, and child linkage

- Antigravity appends to the same `transcript.jsonl` across turns; events are addressed
  by `step_index`.
- Split epochs when a compaction / checkpoint step appears in `transcript.jsonl` (or mark
  a single epoch ending at `cutoff`/`end` when none is present).
- Subagents: grep `invoke_subagent` calls in `transcript.jsonl` and extract each returned
  `conversationId` from the corresponding tool result; follow each child to
  `<root>/brain/<child-conversation-id>/.system_generated/logs/transcript.jsonl` and
  recurse the same way. For `agt` delegates, follow `../delegate-stores.md`.

### Digest filter

Reduce each Antigravity transcript with one `jq` filter before any lens reads it (text up
to 4000 chars, tool calls as name + args up to 400 chars, generic tool outputs up to 300
chars). Raw transcripts never enter the parent's context.

```jq
def clip(n): if type=="string" then .[0:n] else (tojson|.[0:n]) end;
if .type=="USER_INPUT" then {k:"user",id:.step_index,t:(.content|clip(4000))}
elif .type=="PLANNER_RESPONSE" then
  (if (.content // "") != "" then {k:"assistant",id:.step_index,t:(.content|clip(4000))} else empty end),
  (.tool_calls[]? | {k:"call",id:.step_index,n:.name,i:(.args|clip(400))})
elif .type=="GENERIC" then {k:"result",id:.step_index,r:(.content|clip(300))}
else empty end
```

A digest run is a pass only when jq's **stderr is empty** (`jq … 2>err; [ ! -s err ]`).

### Mentor issue repo

The retrospective's mentor issue draft (Deliver step 8) needs mentor's marketplace repo
and installed version. Take the plugin root from the resolved path of
`retro-pr-body-check.sh` (the folder holding `hooks/`, e.g.
`~/.gemini/config/plugins/mentor` for an installed copy or `<checkout>/plugins/mentor`
when loaded through `.agents/plugins.json`):

```bash
plugin_root="<the resolved mentor plugin root>"
[ -f "$plugin_root/plugin.json" ] || { echo "mentor plugin root unresolved" >&2; exit 1; }
version="$(jq -r .version "$plugin_root/plugin.json")"
git -C "$plugin_root" remote get-url origin 2>/dev/null \
  || jq -r '.plugins.mentor.source // empty' "${GEMINI_CONFIG_DIR:-$HOME/.gemini/config}/import_manifest.json" 2>/dev/null \
  || true
```

- A git URL (`git@github.com:owner/repo.git` or `https://github.com/owner/repo.git`)
  becomes `owner/repo`. A local directory source uses `git -C <path> remote get-url origin`.
- Confirm with `gh repo view <owner/repo> --json nameWithOwner,visibility,hasIssuesEnabled`
  and use its `nameWithOwner`.
- Unresolvable: no git remote or manifest source, a host other than GitHub, `gh` missing
  or not signed in, or issues disabled. Record the reason; the report prints the draft as
  not filed.
