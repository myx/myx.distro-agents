#!/usr/bin/env bash
## Check on the name of the handback tool in the harness tool list: PostHandback is declared, and SubagentHandback is not.
## Offline: reads the declaration file of the origin this workspace resolves, and runs nothing.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigWire="$( printf '%s' "$rigHere"/*/AgentsHarnessTools.json )"
[ -f "$rigWire" ] || { echo "⛔ ERROR: tool declaration not found at the origin this workspace resolves: $rigWire -- refusing to report a result" >&2 ; exit 1 ; }

rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	[ "$2" = "$3" ] || { echo "FAIL: $1 -- got '$2', want '$3'" >&2 ; rigFailCount=$(( rigFailCount + 1 )) ; }
}

rigDeclared="$( grep -c '"name":"PostHandback"' "$rigWire" || true )"
rigOld="$( grep -c 'SubagentHandback' "$rigWire" || true )"
rigOther="$( grep -c '"name":"ProposeApprove"' "$rigWire" || true )"

## Control: a tool that is registered reads as registered through the same probe.
rigAssert "the probe finds ProposeApprove, a registered tool" "$rigOther" 1
rigAssert "PostHandback is registered in the harness tool list" "$rigDeclared" 1
rigAssert "SubagentHandback is absent from the harness tool list" "$rigOld" 0

[ "$rigFailCount" -eq 0 ] || exit 1
echo "AgentsHarnessHandbackToolNameCheck: all passed"
