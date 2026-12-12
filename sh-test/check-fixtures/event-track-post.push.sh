#!/usr/bin/env bash
## AgentsEventTrackPostCheck: pushes the rig's comms outboxes until none holds a post. Takes MMDAPP, RIG_TMP and
## the rig's fake curl on PATH.
case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
case "$( command -v curl )" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: curl is not the rig fake" >&2 ; exit 99 ;; esac
cd "$MMDAPP" || exit 99
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SessionComms.decl.include || exit 99
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.CommsCache.decl.include || exit 99
## A post the writer holds back goes in a later pass, so passes repeat until no outbox holds one.
pushRound=0
while [ "$pushRound" -lt 60 ] ; do
	AgentsToolsCommsCachePushAll "$( date +%s )"
	pushLeft=""
	for pushOut in "$MMDAPP/.local/cache/comms"/*/*/outbox.pushing.txt "$MMDAPP/.local/cache/comms"/*/*/outbox.messages.txt ; do
		[ ! -s "$pushOut" ] || pushLeft=yes
	done
	[ -n "$pushLeft" ] || break
	/bin/sleep 1 ; pushRound=$(( pushRound + 1 ))
done
