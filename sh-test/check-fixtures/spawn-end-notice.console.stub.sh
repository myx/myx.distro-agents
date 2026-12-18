#!/usr/bin/env bash
## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli) -- the stand-in of a console and its CLI
## Takes RIG_SCENARIO, RIG_HELPER, RIG_TMP (its skills/ is the member folder) and MDLT_ORIGIN: notes its launch, waits for release-<launch>, and hands back first where
## handback-<launch> says so.
cat > /dev/null
rigLaunch=first ; [ -z "${MDAT_SPAWN_RESUME:-}" ] || rigLaunch=retry
printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"
printf "%s\n" "$MDAT_SPAWN_SANDBOX_ROOT/$MDAT_SPAWN_SESSION_ID.spawn.md" > "$RIG_SCENARIO/record"
printf "%s %s\n" "$rigLaunch" "$MDAT_SPAWN_SESSION_ID" >> "$RIG_SCENARIO/launches"
. "$RIG_HELPER" 2> /dev/null && rigProcNoteFile "$RIG_SCENARIO/$rigLaunch.began" $$
rigLeft=120
while [ "$rigLeft" -gt 0 ] && [ ! -e "$RIG_SCENARIO/release-$rigLaunch" ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
if [ -s "$RIG_SCENARIO/handback-$rigLaunch" ] ; then
	if [ -e "$RIG_SCENARIO/handback-as-native" ] ; then printf "  -> tool: Report the rig step back to whoever asked for it —\n       mcp__myx_distro__PostHandback\n" ; else printf "📦 PostHandback\n" ; fi
	for rigHarness in "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsUniversalHarness.sh ; do break ; done
	MDAT_SKILLSET_ROOT="$RIG_TMP/skills" MDAT_SPAWN_AGENT=rig-member-a bash "$rigHarness" --intern-tool PostHandback < "$RIG_SCENARIO/handback-$rigLaunch" > "$RIG_SCENARIO/handback-$rigLaunch.out" 2>&1
fi
echo finished > "$RIG_SCENARIO/$rigLaunch.done"
exit 0
