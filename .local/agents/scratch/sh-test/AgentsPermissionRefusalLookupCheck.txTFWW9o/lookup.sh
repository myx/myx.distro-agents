#!/usr/bin/env bash
set -u
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.PermissionRecord.decl.include" || exit 90
lookupValue=""
if AgentsToolsPermissionRefusalRecordInto lookupValue "$1" "${2:-}" ; then
	printf '%s\n' "$lookupValue"
	exit 0
fi
exit 1
