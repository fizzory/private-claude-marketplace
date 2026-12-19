#!/usr/bin/env bash
# Antigravity native hooks.json payload adapter for Mentor's five rostered hooks.
# Translates Antigravity camelCase protojson payloads into the hook input/output
# contract used by hooks/{plan-reattach,plan-gate,plan-open,prompt-advisories,plan-continue}.sh.
# Always emits one valid JSON object on stdout and exits 0 (Antigravity blocks
# PreToolUse via {"decision":"deny","reason":"..."} and Stop via {"decision":"continue","reason":"..."}).

set -uo pipefail

EVENT="${1:-}"
emit_empty() { printf '{}\n'; exit 0; }

command -v jq >/dev/null 2>&1 || emit_empty

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
PLUGIN_DIR="$(cd "$SCRIPT_DIR/../.." && pwd -P)"
HOOKS_DIR="$PLUGIN_DIR/hooks"

INPUT="$(cat)" || emit_empty
[ -n "$INPUT" ] || emit_empty
printf '%s' "$INPUT" | jq -e 'type == "object"' >/dev/null 2>&1 || emit_empty

SESSION_ID="$(printf '%s' "$INPUT" | jq -r '.conversationId // ""' 2>/dev/null || true)"
CWD="$(printf '%s' "$INPUT" | jq -r '.cwd // (.workspacePaths[0]? // "") // ""' 2>/dev/null || true)"

map_tool_name() {
  case "${1:-}" in
    write_file|write_to_file) printf 'Write' ;;
    edit_file|replace_file_content|multi_replace_file_content) printf 'Edit' ;;
    *) printf '' ;;
  esac
}

extract_file_path() {
  printf '%s' "$INPUT" | jq -r '
    .toolCall.args
    | if type == "object" then
        (.Path // .TargetFile // .path // .file_path // "")
      else "" end
  ' 2>/dev/null || true
}

case "$EVENT" in
  SessionStart)
    translated="$(jq -nc --arg sid "$SESSION_ID" --arg cwd "$CWD" \
      '{hook_event_name:"SessionStart",session_id:$sid,cwd:$cwd}')"
    raw="$(printf '%s' "$translated" | bash "$HOOKS_DIR/plan-reattach.sh" 2>/dev/null || true)"
    ctx="$(printf '%s' "$raw" | jq -r '.hookSpecificOutput.additionalContext // ""' 2>/dev/null || true)"
    if [ -n "$ctx" ]; then
      jq -nc --arg msg "$ctx" '{injectSteps:[{systemMessage:{systemMessage:$msg}}]}'
    else
      printf '{}\n'
    fi
    ;;

  PreToolUse)
    raw_tool="$(printf '%s' "$INPUT" | jq -r '.toolCall.name // ""' 2>/dev/null || true)"
    mapped_tool="$(map_tool_name "$raw_tool")"
    if [ -z "$mapped_tool" ]; then
      printf '{"decision":"allow"}\n'
      exit 0
    fi
    file_path="$(extract_file_path)"
    translated="$(jq -nc \
      --arg sid "$SESSION_ID" \
      --arg cwd "$CWD" \
      --arg tool "$mapped_tool" \
      --arg fp "$file_path" \
      '{hook_event_name:"PreToolUse",session_id:$sid,cwd:$cwd,tool_name:$tool,tool_input:{file_path:$fp}}')"
    tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/mentor-agy-gate.XXXXXX")" || emit_empty
    trap 'rm -rf -- "$tmp_dir"' EXIT
    rc=0
    printf '%s' "$translated" | bash "$HOOKS_DIR/plan-gate.sh" \
      >"$tmp_dir/out" 2>"$tmp_dir/err" || rc=$?
    if [ "$rc" -eq 2 ]; then
      reason="$(cat "$tmp_dir/err")"
      [ -n "$reason" ] || reason="BLOCKED by mentor: PLAN PHASE is active — approve the plan first."
      jq -nc --arg r "$reason" '{decision:"deny",reason:$r}'
    elif [ "$rc" -eq 0 ]; then
      notice="$(cat "$tmp_dir/out")"
      if [ -n "$notice" ]; then
        jq -nc --arg r "$notice" '{decision:"allow",reason:$r}'
      else
        printf '{"decision":"allow"}\n'
      fi
    else
      printf '{}\n'
    fi
    ;;

  PostToolUse)
    raw_tool="$(printf '%s' "$INPUT" | jq -r '.toolCall.name // ""' 2>/dev/null || true)"
    mapped_tool="$(map_tool_name "$raw_tool")"
    if [ -z "$mapped_tool" ]; then
      printf '{}\n'
      exit 0
    fi
    file_path="$(extract_file_path)"
    if [ -n "$file_path" ] && [ -n "$CWD" ]; then
      case "$file_path" in
        /*|~*) ;;
        *) file_path="${CWD%/}/$file_path" ;;
      esac
    fi
    translated="$(jq -nc \
      --arg sid "$SESSION_ID" \
      --arg cwd "$CWD" \
      --arg tool "$mapped_tool" \
      --arg fp "$file_path" \
      '{hook_event_name:"PostToolUse",session_id:$sid,cwd:$cwd,tool_name:$tool,tool_input:{file_path:$fp}}')"
    # Native Antigravity PostToolUse supports only {} or overwriteResult; discard stdout
    # so the file tool's real output is never overwritten while record-write/auto-open still run.
    printf '%s' "$translated" | bash "$HOOKS_DIR/plan-open.sh" >/dev/null 2>&1 || true
    printf '{}\n'
    ;;

  PreInvocation)
    inv_num="$(printf '%s' "$INPUT" | jq -r 'if has("invocationNum") then .invocationNum else 0 end' 2>/dev/null || echo 0)"
    if [ "$inv_num" != "0" ]; then
      printf '{}\n'
      exit 0
    fi
    prompt="$(printf '%s' "$INPUT" | jq -r '
      (.lastUserInput // "")
      | if test("<USER_REQUEST>\\s*[\\s\\S]*?</USER_REQUEST>") then
          capture("<USER_REQUEST>\\s*(?<inner>[\\s\\S]*?)\\s*</USER_REQUEST>").inner
        else . end
      | sub("^\\s+"; "") | sub("\\s+$"; "")
    ' 2>/dev/null || true)"
    translated="$(jq -nc \
      --arg sid "$SESSION_ID" \
      --arg cwd "$CWD" \
      --arg prompt "$prompt" \
      '{hook_event_name:"UserPromptSubmit",session_id:$sid,cwd:$cwd,prompt:$prompt}')"
    out="$(printf '%s' "$translated" \
      | MENTOR_HOST_STATE_TARGET=antigravity bash "$HOOKS_DIR/prompt-advisories.sh" 2>/dev/null || true)"
    if [ -n "$out" ]; then
      jq -nc --arg msg "$out" '{injectSteps:[{systemMessage:{systemMessage:$msg}}]}'
    else
      printf '{}\n'
    fi
    ;;

  Stop)
    term_reason="$(printf '%s' "$INPUT" | jq -r '.terminationReason // ""' 2>/dev/null || true)"
    if [ -n "$term_reason" ] && [ "$term_reason" != "NO_TOOL_CALL" ]; then
      printf '{}\n'
      exit 0
    fi
    fully_idle="$(printf '%s' "$INPUT" | jq -r 'if has("fullyIdle") then (.fullyIdle | tostring) else "true" end' 2>/dev/null || echo true)"
    if [ "$fully_idle" = "false" ]; then
      bg_json='[{"id":"antigravity-background","status":"running"}]'
    else
      bg_json='[]'
    fi
    translated="$(jq -nc \
      --arg sid "$SESSION_ID" \
      --arg cwd "$CWD" \
      --argjson bg "$bg_json" \
      '{hook_event_name:"Stop",session_id:$sid,cwd:$cwd,background_tasks:$bg}')"
    raw="$(printf '%s' "$translated" \
      | MENTOR_HOST_LABEL=Antigravity bash "$HOOKS_DIR/plan-continue.sh" 2>/dev/null || true)"
    decision="$(printf '%s' "$raw" | jq -r '.decision // ""' 2>/dev/null || true)"
    reason="$(printf '%s' "$raw" | jq -r '.reason // ""' 2>/dev/null || true)"
    if [ "$decision" = "block" ] && [ -n "$reason" ]; then
      jq -nc --arg r "$reason" '{decision:"continue",reason:$r}'
    else
      printf '{}\n'
    fi
    ;;

  *)
    printf '{}\n'
    ;;
esac

exit 0
