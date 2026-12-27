#!/usr/bin/env bash
## AgentsUninstallWorkspaceIntegrationsCheck -- `--uninstall-workspace-integrations` drops the agents' MCP server (myx.distro) from
## .mcp.json, .vscode/mcp.json and .local/agents/mcp.servers.json. Every other entry, the layout around it and the file's mode
## stay; a file without the entry is left byte for byte. Subject: sh-lib/config/AgentsTools.OpUninstallWorkspaceIntegrations.exec.include.
## Red: the operation did not exist, and the rows stayed after the toolset was gone. Offline: one temp workspace.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
[ -f "$rigTool" ] || { echo "⛔ ERROR: the tool is not at the origin: $rigTool -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsUninstallWorkspaceIntegrationsCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1

rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}

rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/agents" "$rigWs/.vscode" "$rigTmp/home" || exit 1
printf '%s\n' '{' '  "mcpServers": {' '    "myx.common": {"command": "/a"},' '    "myx.distro": {"command": "/b", "env": {"K": "v,}"}},' '    "user-own": {"command": "/c"}' '  }' '}' > "$rigWs/.mcp.json"
printf '%s\n' '{"servers": {"myx.common": {"command": "/a"}, "myx.distro": {"command": "/b"}}}' > "$rigWs/.vscode/mcp.json"
printf '%s\n' '{"mcpServers": {"myx.distro": {"command": "/b"}}}' > "$rigWs/.local/agents/mcp.servers.json"
chmod 644 "$rigWs/.mcp.json" "$rigWs/.vscode/mcp.json" "$rigWs/.local/agents/mcp.servers.json"

rigRc=0
( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH=/usr/bin:/bin:/usr/sbin:/sbin MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
	bash "$rigTool" --uninstall-workspace-integrations ) > "$rigTmp/out" 2>&1 < /dev/null || rigRc=$?
rigAssert "the operation passes" "$rigRc" 0
rigAssert ".mcp.json: the entry dropped from the middle, the rest as it was" "$( tr '\n' '|' < "$rigWs/.mcp.json" )" \
	'{|  "mcpServers": {|    "myx.common": {"command": "/a"},|    "user-own": {"command": "/c"}|  }|}|'
rigAssert ".vscode/mcp.json: the last entry dropped with the comma before it" "$( tr '\n' '|' < "$rigWs/.vscode/mcp.json" )" '{"servers": {"myx.common": {"command": "/a"}}}|'
rigAssert "mcp.servers.json: the only entry dropped, the object kept" "$( tr '\n' '|' < "$rigWs/.local/agents/mcp.servers.json" )" '{"mcpServers": {}}|'
rigAssert "the files keep mode 0644, and no temp is left" "$( ls -l "$rigWs/.mcp.json" "$rigWs/.vscode/mcp.json" "$rigWs/.local/agents/mcp.servers.json" | cut -c1-10 | sort -u | tr '\n' ' ' ):$( find "$rigWs" -name '*.json.*' | wc -l | tr -d ' ' )" '-rw-r--r-- :0'
cp -p "$rigWs/.mcp.json" "$rigTmp/before"
( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH=/usr/bin:/bin:/usr/sbin:/sbin MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
	bash "$rigTool" --uninstall-workspace-integrations ) > "$rigTmp/out2" 2>&1 < /dev/null || :
rigAssert "a file without the entry is left byte for byte" "$( cmp -s "$rigTmp/before" "$rigWs/.mcp.json" && echo same )" same

[ "$rigFail" -eq 0 ] || { tail -5 "$rigTmp/out" ; printf '⛔ UNINSTALL WORKSPACE INTEGRATIONS CHECK FAILED: %d of %d assertion(s)\n' "$rigFail" "$(( rigPass + rigFail ))" ; exit 1 ; }
printf 'UNINSTALL_WORKSPACE_INTEGRATIONS: OK (%d assertions, offline)\n' "$rigPass"
