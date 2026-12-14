# Claude Code adapter

Claude Code discovers the command facades in `commands/` and the lifecycle hooks in
`hooks/hooks.json`. Those surfaces add the enforced edit gate, the planning-intent
nudge, the `plan-continue.sh` Stop hook that keeps an approved run going until a terminal
state, plan-file tracking (the per-prompt plan pointer in `prompt-advisories.sh`, `plan-reattach.sh`
SessionStart re-attachment, and automatic `plan_sha256` recording on Write/Edit in
`plan-open.sh`), verifier subagents, and hosted Artifact publishing on top
of the portable skills and `.mentor/` state contract.

Verifier scheduling, model, and effort come from planning → Role resolution (an explicit
session mapping first, otherwise the host's verifier role). The caller
waits for the returned verdict, then saves its block verbatim under the plan's
`verdicts/` directory per `skills/planning/references/verifier-contract.md`; before a
step tick, it saves `verdicts/step-N.md`, appends the PASS row, and records the plan write.
Prefer another model family (SHOULD), recording the actual author and verifier families
or `unknown`; retain the labelled `self-graded` fallback when delegation is unavailable.

## Shared run contract

One Claude session owns each live plan across linked worktrees. A session fork
sees the owner even when Claude reports its start as a resume. Take over a
live claim only at the user's direction, after the prior session has paused
and its admitted edits have finished. Use
`plan-state.sh begin-run <slug> --takeover`. New plan and verdict writes from
the former owner are refused after the transfer.

Stop permits native in-flight jobs silently. For jobs outside that list, run
`plan-state.sh wait <slug> --for "<label>" [--ttl-min N]` before yielding.
The default is 60 minutes, capped by the run lease. The next valid owner prompt
consumes the declaration. A valid owner prompt or SessionStart announces an
expired wait once. Redeclare after a partial completion when work is still pending.
Use a bounded foreground wait if there is no completion wakeup.

A stalled run gets one reason per unchanged plan and effective verdict content.
A valid owner event renews a fresh inactivity lease. After the lease expires,
acquire the run explicitly before continuing. Managed transitions and hooks serialize through a directory lock on the shared `.mentor/` state. Native
continuation uses Python 3.8+ with standard-library `fcntl` on macOS and Linux.
The durable Markdown workflow is available on hosts without native hooks.

Resolve every needed role through planning's
[Role resolution](../../skills/planning/SKILL.md#decision-maker), using an explicit
session mapping first and otherwise an agent's described purpose. Every brief opens
with the plan-level `Goal:`. The full run directive lives in
[After Proceed](../../skills/planning/SKILL.md#implement).

The step order is save `verdicts/step-N.md` → PASS row → `record-write` → tick.
A new tick makes a point-in-time read of the latest saved PASS. Released verdict
paths and optional headers remain readable, and historical ticks remain idempotent;
see the [verifier contract](../../skills/planning/references/verifier-contract.md).
For output reuse, follow the verifier contract's
[Evidence reuse](../../skills/planning/references/verifier-contract.md#evidence-reuse) section.

Read [principles](../../skills/planning/references/principles.md) at planning's named
decision points and selected playbooks' optional Run rules before starting or
resuming. Rationale is editing-only, read when editing or considering an override.
Without subagents, the same scope and evidence run serially with labelled self-grading.

The skills remain the source of workflow behavior. A Claude command should route to
its matching skill instead of duplicating that behavior here.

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
These are references within planning; Mentor still exposes
eight public skills (the retrospective among them) and needs no new playbook command facade. Host tools provide
the read-only research, measurements or variant observations; unavailable tools
leave an explicit evidence gap under the selected reference's contract.

## Retrospective evidence

Host-specific lookup details for the
[retrospective skill](../../skills/retrospective/SKILL.md). The skill's prose stays
host-neutral; these are the Claude Code facts the evidence graph relies on.

### Identity

- Native id variable: `CLAUDE_CODE_SESSION_ID`. Verify it against the transcript
  file's own `sessionId` field before trusting it — the file is the source of
  truth, the env var is only a hint.
- Resolution order: explicit session id/path argument → `CLAUDE_CODE_SESSION_ID`
  verified against `sessionId` → unique cwd + opening-prompt match → **partial**.
  Never pick the newest file.

### Store root and layout

- Root: `${CLAUDE_CONFIG_DIR:-~/.claude}`, overridden by `--claude-config`. An
  unavailable explicit root reports `partial`; it never falls back to the real
  store (this is also how fixtures run).
- Transcript path: `<root>/projects/<proj>/<sid>.jsonl`, where `<proj>` is the
  cwd with every `/` rewritten to `-` (e.g. `/tmp/retro-fixture-proj` →
  `-tmp-retro-fixture-proj`).
- Subagents: `<root>/projects/<proj>/<sid>/subagents/agent-<id>.jsonl` plus
  `agent-<id>.meta.json` (`agentType`, `description`, `toolUseId`, `spawnDepth`).
  Every subagent line carries `"agentId":"<id>","isSidechain":true` and the
  parent's `sessionId`.

### Resume chain and uuid dedupe

- A `--resume` writes a NEW `.jsonl` with a new `sessionId` whose first lines
  replay earlier events with the SAME `uuid`s. A trailer
  `{"type":"last-prompt","lastPrompt":…,"leafUuid":…,"sessionId":"<ORIGINAL sessionId>"}`
  links back to the original session.
- Follow the referenced `sessionId` to chain the files, then dedupe by `uuid`:
  every replayed event is counted once (tracked as `replayed_dropped` in the
  manifest), attributed to the resumed node.

### Compaction marker and summary

- Boundary: `{"type":"system","subtype":"compact_boundary","uuid",`
  `"logicalParentUuid":"<last pre-compaction uuid>",`
  `"compactMetadata":{"trigger":"auto"|"manual","preTokens":N}}`.
- Split epochs at each boundary. The compaction summary is the NEXT user
  message (its text begins "This session is being continued from a previous
  conversation… Summary:"); label it *summary*, not fresh user intent.

### Child linkage

- A subagent is linked to the spawning `tool_use` by `meta.json.toolUseId`
  (equal to the `Agent` tool_use `id` in the parent). Recurse into nested
  subagents the same way.
- An agt worker result appears in the parent as a `tool_result` whose text
  contains `[agt] DONE · success · … · job g-<id> · …`; follow it into the agt
  store (see `../delegate-stores.md`).

### Digest filter

Each transcript is reduced by one `jq` filter before any lens reads it: text up
to 4000 chars, tool calls as name + input up to 400 chars, results up to 300
chars, plus compaction markers and link ids. Tested on a real 1.92 MB transcript
→ 67 KB. Raw transcripts never enter the parent's context.

```jq
def clip(n): if type=="string" then .[0:n] else (tojson|.[0:n]) end;
if .type=="system" and .subtype=="compact_boundary" then {k:"compact",id:.uuid,trigger:.compactMetadata.trigger,pre:.compactMetadata.preTokens}
elif (.type=="user" or .type=="assistant") then (.message.role) as $r | .uuid as $u | (.message.content) as $c
  | if ($c|type)=="string" then {k:$r,id:$u,t:($c|clip(4000))}
    else $c[] | if .type=="text" then {k:$r,id:$u,t:(.text|clip(4000))}
      elif .type=="tool_use" then {k:"call",id:$u,call:.id,n:.name,i:(.input|clip(400))}
      elif .type=="tool_result" then {k:"result",id:$u,call:.tool_use_id,r:(.content|clip(300))}
      else empty end end
else empty end
```

The digest omits identity metadata, so the manifest builder reads `sessionId` and the
`last-prompt` trailer (`{"type":"last-prompt",…,"sessionId":"<original>"}`) directly from
the raw file's head and tail, not from the digest.

A digest run is a pass only when jq's **stderr is empty** — jq's exit status reflects only
its last input line, so a filter error on an earlier line exits 0 while silently dropping
that line. Check `jq … 2>err; [ ! -s err ]`, never the exit code alone.

### Mentor issue repo

The retrospective's mentor issue draft (Deliver step 8) needs mentor's marketplace repo
and installed version. Take the plugin root from the path the skill resolved for
`retro-pr-body-check.sh` (the folder holding `hooks/`): a document read with Read gets no
`${CLAUDE_PLUGIN_ROOT}` substitution, and the Bash tool does not export it. An installed
root is `<config>/plugins/cache/<marketplace>/mentor/<version>`, so the marketplace is the
part above `mentor`; its source is in the host registry:

```bash
plugin_root="<the resolved mentor plugin root>"
[ -f "$plugin_root/plugin.json" ] || { echo "mentor plugin root unresolved" >&2; exit 1; }
version="$(jq -r .version "$plugin_root/plugin.json")"
marketplace="$(basename "$(dirname "$(dirname "$plugin_root")")")"
jq -r --arg m "$marketplace" '.[$m].source
  | if .source == "github" then .repo
    elif .source == "git" then .url
    elif .source == "directory" then "dir:" + .path
    else empty end' "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/known_marketplaces.json"
```

- A `github` source is already `owner/repo`. A `git` URL (`git@github.com:owner/repo.git`
  or `https://github.com/owner/repo.git`) becomes `owner/repo`. A `dir:<path>` source,
  or a plugin root outside `plugins/cache/` (a development load), uses
  `git -C <path> remote get-url origin`, then the same parsing.
- Confirm with `gh repo view <owner/repo> --json nameWithOwner,visibility,hasIssuesEnabled`
  and use its `nameWithOwner`, which follows renames and transfers.
- Unresolvable: no registry entry, a host other than GitHub, `gh` missing or not signed
  in, or issues disabled. Record the reason; the report prints the draft as not filed.
