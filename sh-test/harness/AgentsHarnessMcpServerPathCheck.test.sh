#!/usr/bin/env bash
## AgentsHarnessMcpServerPathCheck -- the PATH an MCP server is registered with is composed from its MDLT_ORIGIN (the family's
## sh-scripts, its myx.common) and the workspace's own project folders, as the console path include composes them, with the
## guard folder first. Never the installing caller's PATH: a caller in another workspace leaks that workspace's folders.
## Subject: AgentsHarnessMcpConfigServersPrimary (sh-lib/harness/AgentsHarnessMcpConfig.decl.include).
## Red: the PATH was the guard folder and then the caller's PATH, whole. Offline: one temp workspace, stand-in server scripts.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigLib="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
for rigFile in "$rigLib/harness/AgentsHarnessMcpConfig.decl.include" "$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/console-.local-path.include" ; do
	[ -f "$rigFile" ] || rigRefuse "not found at the origin this workspace resolves: $rigFile"
done
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessMcpServerPathCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1

rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}

rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/agents" "$rigWs/.local/myx/myx.distro-agents/sh-scripts" "$rigWs/.local/myx/myx.distro-.local/sh-lib" || exit 1
printf '#!/bin/sh\nexit 0\n' > "$rigWs/.local/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
chmod +x "$rigWs/.local/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
cp "$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/console-.local-path.include" "$rigWs/.local/myx/myx.distro-.local/sh-lib/" || exit 1
printf 'rig rig-cmd %s/source/rig/rig-proj/sh-scripts\n' "$rigWs" > "$rigWs/.local/distro-commands.txt"

rigServerPath="$(
	. "$rigLib/harness/AgentsHarnessMcpConfig.decl.include" || exit 1
	MMDAPP="$rigWs" ; MDLT_ORIGIN="$rigWs/.local" ; PATH="/rig-foreign/ws/source/myx/x/sh-scripts:$PATH"
	AgentsHarnessMcpConfigServersPrimary
	while IFS=$'\t' read -r rigKind rigKey rigValue ; do
		[ "$rigKind" = envpair ] && [ "$rigKey" = PATH ] || continue
		printf '%s' "$rigValue"
		break
	done <<< "$harnessMcpSpec"
)"
[ -n "$rigServerPath" ] || rigRefuse "the composition registered no server PATH"
rigForeign=clean rigFirst="${rigServerPath%%:*}" rigHas=""
case ":$rigServerPath:" in *":/rig-foreign/"*) rigForeign=foreign ;; esac
[ "$rigFirst" != "$rigWs/.local/agents/guard-bin" ] || rigFirst=guard
for rigWant in "origin:$rigWs/.local/myx/myx.distro-agents/sh-scripts" "common:$rigWs/.local/myx/myx.common/os-myx.common/host/tarball/bin" \
	"project:$rigWs/source/rig/rig-proj/sh-scripts" "system:/usr/bin" ; do
	case ":$rigServerPath:" in *":${rigWant#*:}:"*) rigHas="$rigHas ${rigWant%%:*}" ;; esac
done
rigAssert "no folder of the installing caller's PATH" "$rigForeign" clean
rigAssert "the guard folder first" "$rigFirst" guard
rigAssert "the origin's sh-scripts and its myx.common, the workspace's project folders, the system folders" "$rigHas" " origin common project system"

[ "$rigFail" -eq 0 ] || { printf '⛔ MCP SERVER PATH CHECK FAILED: %d of %d assertion(s)\n' "$rigFail" "$(( rigPass + rigFail ))" ; exit 1 ; }
printf 'MCP_SERVER_PATH: OK (%d assertions, offline)\n' "$rigPass"
