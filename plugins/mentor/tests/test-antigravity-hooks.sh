#!/usr/bin/env bash
# Deterministic tests for Mentor's native Antigravity hooks.json adapter and
# ANTIGRAVITY_CONVERSATION_ID session ownership.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd -P)"
PLUGIN_DIR="$(cd "$SCRIPT_DIR/.." && pwd -P)"
ADAPTER="$PLUGIN_DIR/adapters/antigravity/hook-adapter.sh"
HOOKS_JSON="$PLUGIN_DIR/hooks.json"
BEGIN="$PLUGIN_DIR/hooks/begin-plan.sh"
APPROVE="$PLUGIN_DIR/hooks/approve-plan.sh"
PLANSTATE="$PLUGIN_DIR/hooks/plan-state.sh"

command -v jq >/dev/null 2>&1 || { echo "FATAL: jq required" >&2; exit 1; }

SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/mentor-agy-hooks-test.XXXXXX")"
REPO="$SANDBOX/repo"
trap 'rm -rf -- "$SANDBOX"' EXIT

mkdir -p "$REPO/src"
git init -q -b main "$REPO"
git -C "$REPO" config user.email test@example.com
git -C "$REPO" config user.name Test
printf 'hello\n' > "$REPO/src/app.txt"
git -C "$REPO" add -A
git -C "$REPO" commit -qm init

PASS=0; FAIL=0
chk() {
  local desc="$1"; shift
  if "$@"; then
    PASS=$((PASS + 1)); printf '  ok   %s\n' "$desc"
  else
    FAIL=$((FAIL + 1)); printf '  FAIL %s\n' "$desc"
  fi
}

run_agy() {
  local event="$1" payload="$2"
  (
    cd "$PLUGIN_DIR"
    printf '%s' "$payload" \
      | env -u CLAUDE_CODE_SESSION_ID -u CODEX_THREAD_ID -u ANTIGRAVITY_CONVERSATION_ID \
          HOME="$SANDBOX/home" GEMINI_CONFIG_DIR="$SANDBOX/gemini-config" \
          MENTOR_PLAN_OPEN=off \
          bash "$ADAPTER" "$event"
  )
}

run_cli() {
  local conv="$1"; shift
  (
    cd "$REPO"
    env -u CLAUDE_CODE_SESSION_ID -u CODEX_THREAD_ID \
      HOME="$SANDBOX/home" GEMINI_CONFIG_DIR="$SANDBOX/gemini-config" \
      ANTIGRAVITY_CONVERSATION_ID="$conv" \
      bash "$@"
  )
}

echo "== A. hooks.json schema and fail-open behavior =="
chk "hooks.json is valid JSON" jq -e '.["mentor-lifecycle"] | type == "object"' "$HOOKS_JSON" >/dev/null
chk "adapter handles empty stdin with {}" bash -c 'test "$(printf "" | bash "'"$ADAPTER"'" PreToolUse)" = "{}"'
chk "adapter handles invalid JSON with {}" bash -c 'test "$(printf "not-json" | bash "'"$ADAPTER"'" Stop)" = "{}"'

echo
echo "== B. PreInvocation planning-intent nudge + debouncing =="
payload_nudge="$(jq -nc --arg cwd "$REPO" \
  '{hookEventName:"PreInvocation",conversationId:"agy-conv-1",cwd:$cwd,invocationNum:0,lastUserInput:"<USER_REQUEST>\nhelp me plan the database migration\n</USER_REQUEST>"}')"
out_nudge="$(run_agy PreInvocation "$payload_nudge")"
chk "invocationNum==0 injects planning-intent nudge via injectSteps.systemMessage" \
  bash -c 'printf "%s" "$1" | jq -e ".injectSteps[0].systemMessage.systemMessage | contains(\"planning request\")" >/dev/null' _ "$out_nudge"

payload_followup="$(jq -nc --arg cwd "$REPO" \
  '{hookEventName:"PreInvocation",conversationId:"agy-conv-2",cwd:$cwd,invocationNum:1,lastUserInput:"help me plan the database migration"}')"
out_followup="$(run_agy PreInvocation "$payload_followup")"
chk "invocationNum>0 debounces to {}" test "$out_followup" = "{}"

echo
echo "== C. PreToolUse edit gate + PostToolUse plan_sha256 + SessionStart reattach =="
run_cli "agy-conv-gate" "$BEGIN" demo-plan >/dev/null 2>&1

payload_src_write="$(jq -nc --arg cwd "$REPO" --arg path "$REPO/src/app.txt" \
  '{hookEventName:"PreToolUse",conversationId:"agy-conv-gate",cwd:$cwd,toolCall:{id:"t1",name:"write_file",args:{Path:$path}}}')"
out_deny="$(run_agy PreToolUse "$payload_src_write")"
chk "PreToolUse denies in-repo write_file with decision=deny and exit 0" \
  bash -c 'printf "%s" "$1" | jq -e ".decision == \"deny\" and (.reason | contains(\"BLOCKED by mentor\"))" >/dev/null' _ "$out_deny"

payload_plan_write="$(jq -nc --arg cwd "$REPO" --arg path "$REPO/.mentor/plans/demo-plan/plan.md" \
  '{hookEventName:"PreToolUse",conversationId:"agy-conv-gate",cwd:$cwd,toolCall:{id:"t2",name:"write_file",args:{Path:$path}}}')"
out_allow="$(run_agy PreToolUse "$payload_plan_write")"
chk "PreToolUse allows gate-exempt .mentor plan write" \
  bash -c 'printf "%s" "$1" | jq -e ".decision == \"allow\"" >/dev/null' _ "$out_allow"

payload_sidecar="$(jq -nc --arg cwd "$REPO" --arg path "$REPO/.mentor/plans/demo-plan/.state.json" \
  '{hookEventName:"PreToolUse",conversationId:"agy-conv-gate",cwd:$cwd,toolCall:{id:"t3",name:"edit_file",args:{Path:$path}}}')"
out_sidecar="$(run_agy PreToolUse "$payload_sidecar")"
chk "PreToolUse denies direct .state.json sidecar edits" \
  bash -c 'printf "%s" "$1" | jq -e ".decision == \"deny\" and (.reason | contains(\"sidecar\"))" >/dev/null' _ "$out_sidecar"

# Create the plan file, test PostToolUse relative path handling + plan_sha256 recording
run_cli "agy-conv-gate" "$PLANSTATE" start demo-plan >/dev/null 2>&1
sleep 1
cat > "$REPO/.mentor/plans/demo-plan/plan.md" <<'EOF'
# Demo Plan

## Goal check
`true`

## Decision log
| # | Decision | Why | Evidence | Result | Review? |
|---|---|---|---|---|---|

## Implementation steps
1. First step
   Done when: `true`
EOF

payload_post="$(jq -nc --arg cwd "$REPO" \
  '{hookEventName:"PostToolUse",conversationId:"agy-conv-gate",cwd:$cwd,toolCall:{id:"t4",name:"write_file",args:{Path:".mentor/plans/demo-plan/plan.md"}}}')"
out_post="$(run_agy PostToolUse "$payload_post")"
chk "PostToolUse returns strict empty object {}" test "$out_post" = "{}"
drift_after="$(run_cli "agy-conv-gate" "$PLANSTATE" drift demo-plan)"
chk "PostToolUse recorded plan_sha256 (drift == known)" test "$drift_after" = "known"

payload_start="$(jq -nc --arg cwd "$REPO" \
  '{hookEventName:"SessionStart",conversationId:"agy-conv-gate",cwd:$cwd}')"
out_start="$(run_agy SessionStart "$payload_start")"
chk "SessionStart injects live draft re-attachment systemMessage" \
  bash -c 'printf "%s" "$1" | jq -e ".injectSteps[0].systemMessage.systemMessage | contains(\"mentor plan: demo-plan\")" >/dev/null' _ "$out_start"

echo
echo "== D. ANTIGRAVITY_CONVERSATION_ID run ownership + Stop continuation =="
run_cli "agy-conv-gate" "$APPROVE" >/dev/null 2>&1
run_cli "agy-conv-gate" "$PLANSTATE" set demo-plan in_progress >/dev/null 2>&1
chk "approve-plan claimed .run-<ANTIGRAVITY_CONVERSATION_ID> marker" \
  test -f "$REPO/.mentor/.run-agy-conv-gate"

# In-flight background task (fullyIdle=false) must allow stop silently
payload_stop_busy="$(jq -nc --arg cwd "$REPO" \
  '{hookEventName:"Stop",conversationId:"agy-conv-gate",cwd:$cwd,terminationReason:"NO_TOOL_CALL",fullyIdle:false,continuationActive:false}')"
out_stop_busy="$(run_agy Stop "$payload_stop_busy")"
chk "Stop permits in-flight background work when fullyIdle==false" test "$out_stop_busy" = "{}"

# User canceled must allow stop silently
payload_stop_cancel="$(jq -nc --arg cwd "$REPO" \
  '{hookEventName:"Stop",conversationId:"agy-conv-gate",cwd:$cwd,terminationReason:"USER_CANCELED",fullyIdle:true,continuationActive:false}')"
out_stop_cancel="$(run_agy Stop "$payload_stop_cancel")"
chk "Stop never blocks on USER_CANCELED" test "$out_stop_cancel" = "{}"

# Normal completion while in_progress and fullyIdle==true issues continue
payload_stop_idle="$(jq -nc --arg cwd "$REPO" \
  '{hookEventName:"Stop",conversationId:"agy-conv-gate",cwd:$cwd,terminationReason:"NO_TOOL_CALL",fullyIdle:true,continuationActive:false}')"
out_stop_idle="$(run_agy Stop "$payload_stop_idle")"
chk "Stop issues decision=continue with Antigravity session reason" \
  bash -c 'printf "%s" "$1" | jq -e ".decision == \"continue\" and (.reason | contains(\"continue demo-plan\")) and (.reason | contains(\"Antigravity session\"))" >/dev/null' _ "$out_stop_idle"

# Second consecutive stop on unchanged plan allows stop (bounded stall behavior)
out_stop_second="$(run_agy Stop "$payload_stop_idle")"
chk "Stop allows stop after single stall continuation on unchanged plan" test "$out_stop_second" = "{}"

# Foreign conversation cannot mutate owned plan
out_foreign_rc=0
run_cli "agy-conv-other" "$PLANSTATE" set demo-plan implemented >/dev/null 2>&1 || out_foreign_rc=$?
chk "Foreign ANTIGRAVITY_CONVERSATION_ID is refused by run ownership guard" test "$out_foreign_rc" -ne 0

echo
echo "RESULT: PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
