#!/usr/bin/env bash
## Makes the scan differ from what session $1 was given, for AgentsHarnessIdleWaitCheck.
. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SessionChat.decl.include
. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.InputScanDef.decl.include
rigViewFile="$( AgentsToolsInputScanViewFile "$1" grooming rig-a )" || exit 1
[ -f "$rigViewFile" ] || exit 2
LC_ALL=C grep -v -F 'state-and-lock (routine-grooming)' "$rigViewFile" > "$rigViewFile.rig" ; mv -f "$rigViewFile.rig" "$rigViewFile"
AgentsToolsSessionChatPointerSet "$1" scan:grooming:rig-a 0-0
## The scan is read again at the next wait, though its last look is inside its TTL: a cycle of a duty is longer than that.
rm -f "$MMDAPP/.local/agents/sessions/$1/wait/probed" 2> /dev/null
## A stored wait holds the report it last returned as the baseline of its source, and a report the same as that is no arrival: the cycle's work made the next one differ.
rm -f "$MMDAPP/.local/agents/sessions/$1/wait/"base.* 2> /dev/null
