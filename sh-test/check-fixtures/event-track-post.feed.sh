#!/usr/bin/env bash
## AgentsEventTrackPostCheck: two feed posters into one thread. Takes MMDAPP, RIG_TMP, RIG_STARTER, RIG_JOINER,
## RIG_THREAD and the rig's fake curl on PATH.
case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
case "$( command -v curl )" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: curl is not the rig fake" >&2 ; exit 99 ;; esac
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || { echo "RIG-GUARD: the process helper of the rig is missing from the package" >&2 ; exit 99 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackFeed.decl.include || { echo "RIG-GUARD: the feed library does not load" >&2 ; exit 99 ; }
AgentsToolsEventTrackFeedEventTrackFeedOpen "$RIG_STARTER" "$RIG_THREAD" ; AgentsToolsEventTrackFeedEventTrackFeedOpen "$RIG_JOINER" "$RIG_THREAD"
AgentsToolsEventTrackFeedEventTrackFeedRun "$RIG_STARTER" magic-coordinator "$RIG_THREAD" & feedStarter=$!
AgentsToolsEventTrackFeedEventTrackFeedRun "$RIG_JOINER" magic-tester "$RIG_THREAD" & feedJoiner=$!
rigProcNote "$feedStarter" "$feedJoiner"
for lineNo in 1 2 3 4 ; do
	printf "2030-01-01T00:20:0%sZ TOOL Read path=/a/starter-%s.md -> ok 10B/1L 1ms\n" "$lineNo" "$lineNo" | AgentsToolsEventTrackFeedEventTrackFeedAppend "$RIG_STARTER"
	printf "2030-01-01T00:20:0%sZ TOOL Read path=/b/joiner-%s.md -> ok 10B/1L 1ms\n" "$lineNo" "$lineNo" | AgentsToolsEventTrackFeedEventTrackFeedAppend "$RIG_JOINER"
	sleep 1
done
printf "2030-01-01T00:20:05Z MODEL model=rig-model-b service=scaleway host=api.rig.example\n" | AgentsToolsEventTrackFeedEventTrackFeedAppend "$RIG_JOINER"
sleep 5
printf "2030-01-01T00:20:06Z RESTART n=1 summary=10B\n" | AgentsToolsEventTrackFeedEventTrackFeedAppend "$RIG_JOINER"
printf "2030-01-01T00:20:07Z TOOL Read path=/a/starter-5.md -> ok 10B/1L 1ms\n" | AgentsToolsEventTrackFeedEventTrackFeedAppend "$RIG_STARTER"
printf "2030-01-01T00:20:07Z TOOL Read path=/b/joiner-5.md -> ok 10B/1L 1ms\n" | AgentsToolsEventTrackFeedEventTrackFeedAppend "$RIG_JOINER"
sleep 12
rigProcSignal TERM "$feedStarter" "$feedJoiner" || : ; wait "$feedStarter" "$feedJoiner" 2> /dev/null || :
