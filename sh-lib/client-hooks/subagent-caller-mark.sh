#!/usr/bin/env bash
## subagent-caller-mark.sh -- the PreToolUse hook that adds the payload's `agent_id` to the tool input as `caller_agent_id`,
## since the MCP request names no agent (MAGIC.md, `harness-subagent-checklist`). A call of the main session has no agent_id:
## no output, exit 0, no change. It gives no permission decision. A REAL SCRIPT: installed by copying, runs as it stands, and
## loads SubagentCallerMark.awk from the package's sh-lib. Class `native`: our own universal harness has no subagents.

IFS= read -r -d '' hookInput || :
case "$hookInput" in *'"agent_id"'*) ;; *) exit 0 ;; esac
hookWs="${MMDAPP:-${CLAUDE_PROJECT_DIR:-}}"
hookWs="${hookWs%/}"
[ -n "$hookWs" ] && [ -d "$hookWs" ] || exit 0
hookAwk="${MDLT_ORIGIN:-$hookWs/.local}/myx/myx.distro-agents/sh-lib/client-hooks/SubagentCallerMark.awk"
[ -f "$hookAwk" ] || exit 0
LC_ALL=C awk -f "$hookAwk" <<< "$hookInput" || :
exit 0
