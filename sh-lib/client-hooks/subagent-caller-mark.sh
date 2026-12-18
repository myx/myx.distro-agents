#!/usr/bin/env bash
## subagent-caller-mark.sh -- the PreToolUse hook that adds the payload's `agent_id` to the tool input as `caller_agent_id`,
## since the MCP request names no agent (MAGIC.md, `harness-subagent-checklist`). It alone sets that key: a call that already
## carries it is denied. A call of the main session has no agent_id: no output, exit 0, no change. It never allows or asks. A REAL SCRIPT: installed by copying, runs as it stands, with
## its reader subagent-caller-mark.awk installed beside it. Class `native`: our own universal harness has no subagents.

[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
IFS= read -r -d '' hookInput || :
case "$hookInput" in *'"agent_id"'*|*'"caller_agent_id"'*) ;; *) exit 0 ;; esac
## A client runs a hook with no MDLT_ORIGIN, so nothing is read from an origin. It fails closed: exit 2 blocks the call.
[ -f "${0%/*}/subagent-caller-mark.awk" ] || { echo "⛔ ERROR: subagent-caller-mark.sh: its reader subagent-caller-mark.awk is not beside it, so the call is blocked rather than read as the parent's -- run --install-workspace-restrictions" >&2 ; exit 2 ; }
LC_ALL=C awk -f "${0%/*}/subagent-caller-mark.awk" <<< "$hookInput" || { echo "⛔ ERROR: subagent-caller-mark.sh: its reader failed, so the call is blocked" >&2 ; exit 2 ; }
exit 0
