#!/usr/bin/env bash
set -e

## AgentsHarnessMcpMirror.sh -- renders the harness tool floor as an MCP tools/list
## array, DERIVED from the same AgentsHarnessTools.json the harness puts on the
## wire. Nothing here is a second list: a tool appears in this output because it is
## declared to the model, so the mirror cannot drift from the floor it mirrors.
##
## The two shapes differ only in their envelope. The wire carries
## {"type":"function","function":{"name","description","parameters"}} and MCP carries
## {"name","description","inputSchema"}, so this rewrites the envelope and copies each
## declaration's own raw JSON through untouched -- a description already escaped for
## the wire is already escaped for MCP, and re-escaping it would corrupt it.
##
## Parsed in one pass by AgentsHarnessMcpMirror.awk, which is not the reader the harness
## runs its own responses through: a list rendered by the same code that consumes it
## proves only that the two agree.
##
## Usage: AgentsHarnessMcpMirror.sh [declarations-path] [excluded-names]. An empty first
## argument takes the default file; the second is a space-separated list of tool names
## left out of the array.
##
## Issues no request and touches no host. The array goes to stdout and every diagnostic
## to stderr; the whole array is buffered and printed at the end, so a run that fails
## partway leaves nothing on stdout that reads as a finished floor. Every failure is
## loud, because an empty read must never read as a floor that
## declares no tools.

mirrorFile="${1:-$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessTools.json}"
mirrorAwk="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessMcpMirror.awk"

if [ ! -f "$mirrorFile" ] ; then
	printf '%s\n' "AgentsHarnessMcpMirror: ⛔ ERROR: no tool declarations to read at $mirrorFile" >&2
	printf '%s\n' "  fix:  pass the declarations file, or run this from the package sh-lib" >&2
	exit 1
fi
if [ ! -f "$mirrorAwk" ] ; then
	printf '%s\n' "AgentsHarnessMcpMirror: ⛔ ERROR: the mirror renderer is missing from this package: $mirrorAwk" >&2
	printf '%s\n' "  fix:  re-run this workspace's own release step to restore sh-lib" >&2
	exit 1
fi

mirrorToolsJson="$( < "$mirrorFile" )"

## The read cap stated in the descriptions is the one applied on the path being served:
## an MCP client's unless the caller names another (a wire the harness hosts).
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessReadCap.exec.include"
mirrorToolsJson="$( printf '%s\n' "$mirrorToolsJson" | LC_ALL=C sed "s/{{READ_CAP_BYTES}}/${MDAT_READ_CAP_BYTES:-$agentsReadCapMcp}/g" )"
## Every tool takes background, timeout and timeout_action: the declarations say so here, as the harness's own do.
mirrorToolsJson="$( printf '%s\n' "$mirrorToolsJson" | LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessTaskArgsFill.awk" )"

if [ -z "$mirrorToolsJson" ] ; then
	printf '%s\n' "AgentsHarnessMcpMirror: ⛔ ERROR: ${mirrorFile##*/} holds no tool declarations -- an empty read must never read as a clean run" >&2
	printf '%s\n' "  fix:  re-run this workspace's own release step to restore sh-lib" >&2
	exit 1
fi

## One pass renders the whole array, and every refusal is the awk's own: nothing on
## stdout and a nonzero status, which set -e hands on as this script's.
printf '%s\n' "$mirrorToolsJson" | LC_ALL=C awk -v mirrorExclude="${2:-}" -f "$mirrorAwk"
