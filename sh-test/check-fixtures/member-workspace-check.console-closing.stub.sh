#!/usr/bin/env bash
## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli) stand-in: records each start with its record status, hands back only when resumed.
rigRecord="$MDAT_SPAWN_SANDBOX_ROOT/$MDAT_SPAWN_SESSION_ID.spawn.md"
rigStatus="$( sed -n '/^status: / { s///p ; q ; }' "$rigRecord" 2> /dev/null )"
printf '%s\n' "${rigStatus:-none}" > "$RIG_SCENARIO/start.${MDAT_SPAWN_RESUME:-launch}"
cat > /dev/null
printf 'rig-cli\n' > "$MDAT_SPAWN_LAUNCH_MARKER"
if [ "${MDAT_SPAWN_RESUME:-}" = true ] ; then printf '📦 PostHandback\n' ; exit 0 ; fi
printf '%s\n' "$rigRecord" > "$RIG_SCENARIO/record.path"
rigTranscript=""
[ ! -s "${MDAT_SPAWN_LAUNCH_MARKER%/launch}/transcript" ] || IFS= read -r rigTranscript < "${MDAT_SPAWN_LAUNCH_MARKER%/launch}/transcript"
[ -n "$rigTranscript" ] && [ -f "$rigTranscript" ] && printf 'yes\n' > "$RIG_SCENARIO/transcript.seen"
case "${RIG_CLOSE:-open}" in
	record)
		## The start's own stamp is compare-then-move: a closer writing inside it can be lost, so it goes first.
		rigStampLeft=10 ; while [ "$rigStampLeft" -gt 0 ] && ! grep -q '^run-process: ' "$rigRecord" ; do sleep 1 ; rigStampLeft=$(( rigStampLeft - 1 )) ; done
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SessionStore.Paths.decl.include
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SessionStore.Write.decl.include
		sed 's/^status: spawn-started$/status: spawn-ended-without-close/' "$rigRecord" | AgentsSpawnRecordWrite "$rigRecord"
	;;
	dismissed)
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SessionTranscript.decl.include
		AgentsToolsSessionTranscriptAppend "$rigTranscript" "$( date -u +%Y-%m-%dT%H:%M:%SZ ) DISMISSED"$'\n'"> WAIT-RESULT: DISMISSED"
	;;
	ending)
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SessionTranscript.decl.include
		AgentsToolsSessionTranscriptAppend "$rigTranscript" "$( date -u +%Y-%m-%dT%H:%M:%SZ ) ENDING item=rig-item kind=dismissed by=rig text=taskstop"
	;;
esac
exit 0
