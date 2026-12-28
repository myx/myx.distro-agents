#!/usr/bin/env bash
## AgentsHotPathWalksCheck -- the reads of every run record, of every item of a board state, of every
## session store, of every inbox, of every pending question and of every vault reached through the place roots, in the tooling,
## each on a list with its reason. A working workspace
## holds thousands of run folders under .local/agents/spawned, as many session stores under sessions/,
## a thousand and more question records under .local/agents/pending,
## and hundreds of items in a board state, so a `grep`, an `awk`, a `find` or a `for` over
## `spawned/*/*.spawn.md`, `sessions/*/<file>`, `pending/*.md` or `board/<state>/*.md` costs each call that asks it, and a call
## path (a schedule pass, a Wait round, a permission gate, a start) must take a kept list or an index
## instead (epic S10.37). This check reads the code, never the clock: a walk is slow code wherever it
## stands, and the list says why each one is still there.
## Guards: every walk of sh-lib and sh-scripts is on the list, matched by the function it stands in (a
## walk at file level, outside any function, matches by file), as often as the list says; every row's
## reason is a named one; a named reason the tooling uses is one the list defines; the control lines find
## a walk in each store-path shape and no glob that names one file. A store path is recognised however
## it is written: the literal, a place function in a command substitution, a variable set by a place
## function's ...Into form, a variable assigned from the place function, or a vault path built from the
## loop variable of a place-roots walk.
## Offline: reads the source tree alone; nothing is requested.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHotPathWalksCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}

## The reasons a walk stands, each by its name.
rigReasons(){
	printf '%s\n' \
		'@one-off|an operation a person or a review runs by hand, or a report: once, not on a pass, a round, a gate or a start' \
		'@kept|the refresh of a kept list or measure, bounded by its TTL or its stamp, so the walk runs once per bound and every caller in between reads the list' \
		'@fallback|taken only while the index it stands behind is not marked complete (children/.indexed) or not there: the index answers whenever it stands' \
		'@housekeeping|the housekeeping on its own bound (every 5 minutes at most on a render, or once a main-loop iteration): it reads the store whole by design, to close what a dead run left open or to say what fell due' \
		'@rebuild|the spawned-sessions registry rebuilt whole, which is its doctrine (never maintained beside the store): by the writer of the records (the spawn proxy as it makes or closes one, the session control as it starts), by the housekeeping and the collect that follow it on their own bound, or by the render and the operation that ask for one'
}
## The list. One line a function: file under the package|function (empty for top-level code)|how many walks it holds|reason.
rigList(){
	printf '%s\n' \
		'sh-lib/board/AgentsTools.BoardHousekeeping.decl.include|AgentsToolsAdvanceSpawnHousekeeping|7|@housekeeping' \
		'sh-lib/board/AgentsTools.BoardHousekeeping.decl.include|AgentsToolsBoardHousekeeping|1|@housekeeping' \
		'sh-lib/items/AgentsTools.ProcessedRetention.decl.include|AgentsToolsProcessedRetention|2|@housekeeping' \
		'sh-lib/board/AgentsTools.BoardActiveItemsRowsInto.decl.include|AgentsToolsBoardActiveItemsRowsInto|1|@kept' \
		'sh-lib/board/AgentsTools.BoardStatesStateCounts.decl.include|AgentsToolsBoardStatesStateCounts|2|@one-off' \
		'sh-lib/board/AgentsTools.OpBoardQueue.exec.include||1|@one-off' \
		'sh-lib/run/AgentsTools.ManagerSessionKill.decl.include|AgentsToolsManagerSessionKill|1|@one-off' \
		'sh-lib/manager/AgentsTools.ManagerSessionRows.decl.include|AgentsToolsManagerSessionRowsScope|3|@one-off' \
		'sh-lib/manager/AgentsTools.ManagerSessionRows.decl.include|AgentsToolsManagerSessionRows|2|@kept' \
		'sh-lib/session/AgentsTools.SessionStoreSessionRowsInto.decl.include|AgentsToolsSessionStoreSessionRowsInto|1|@rebuild' \
		'sh-lib/session/AgentsTools.SessionStateIndex.decl.include|AgentsToolsSessionStateIndex|1|@kept' \
		'sh-lib/session/AgentsTools.SessionStateIndex.decl.include|AgentsToolsSessionStateIndexEntryPut|1|@fallback' \
		'sh-lib/manager/AgentsTools.OpManagerSessionControlStart.exec.include||1|@rebuild' \
		'sh-lib/inbox/AgentsTools.OpUpsertInboxInquiry.exec.include||1|@fallback' \
		'sh-lib/session/AgentsTools.SessionControlStart.decl.include|AgentsToolsSessionControlStartCheckWorkspace|1|@rebuild' \
		'sh-lib/session/AgentsTools.ChildrenIndex.decl.include|AgentsToolsChildrenIndex|1|@housekeeping' \
		'sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxyRun.exec.include||3|@rebuild' \
		'sh-lib/rig/AgentsTools.RigFlowClient.decl.include|AgentsToolsRigFlowClientReport|2|@kept' \
		'sh-lib/run/AgentsTools.ManagerSessionKill.decl.include|AgentsToolsManagerSessionKillFinish|1|@one-off' \
		'sh-lib/session/AgentsTools.SpawnedAllRecordsInto.decl.include|AgentsToolsSpawnedAllRecordsInto|1|@fallback' \
		'sh-lib/session/AgentsTools.StartedRecords.decl.include|AgentsToolsSpawnedChildRecordsInto|1|@fallback' \
		'sh-lib/session/AgentsTools.SpawnedRegistryFileInto.decl.include|AgentsToolsSpawnedRegistryFileInto|1|@kept' \
		'sh-lib/session/AgentsTools.SessionTokens.decl.include|AgentsToolsSessionTokens|1|@one-off' \
		'sh-lib/session/AgentsTools.SessionTokens.decl.include|AgentsToolsSessionTokensSessionTokensRollupRows|0|@kept' \
		'sh-lib/spawn/AgentsTools.CleanupSweep.decl.include|AgentsToolsCleanupSweep|1|@housekeeping' \
		'sh-lib/session/AgentsTools.SessionStore.decl.include|AgentsToolsSessionStoreSpawnedRecords|1|@one-off' \
		'sh-lib/session/AgentsTools.SessionStore.decl.include|AgentsToolsSessionStoreSessionDeathSessions|1|@one-off' \
		'sh-lib/session/AgentsTools.SessionStoreSessionFeedLinesSince.decl.include|AgentsToolsSessionStoreSessionFeedLinesSince|1|@one-off' \
		'sh-lib/spawn/AgentsTools.SpawnSandbox.decl.include|AgentsToolsSpawnSandboxSessionRigControlRows|1|@kept' \
		'sh-lib/board/AgentsTools.BoardDependencies.decl.include|AgentsToolsBoardDependencies|1|@housekeeping' \
		'sh-lib/session/AgentsTools.SessionChat.decl.include|AgentsToolsSessionChatMessagesToSince|1|@one-off' \
		'sh-lib/inbox/AgentsTools.ReflectionSweepCutoff.decl.include||1|@one-off' \
		'sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include|AgentsToolsRegistryRenderSpawnedSessions|1|@rebuild' \
		'sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include|AgentsToolsRegistryRenderSpawnedSessionsKept|3|@rebuild' \
		'sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include|AgentsToolsRegistrySpawnedSessionsRebuild|2|@rebuild' \
		'sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include|AgentsToolsRegistrySpawnedSessions|2|@rebuild' \
		'sh-lib/team-data/AgentsTools.StrayStore.decl.include|AgentsToolsStrayStoreList|1|@one-off' \
		'sh-lib/board/AgentsTools.BoardDispatchRuns.decl.include|AgentsToolsBoardDispatchRuns|1|@one-off' \
		'sh-lib/questions/AgentsTools.PendingPaths.decl.include|AgentsToolsPendingPathsKeys|1|@kept' \
		'sh-lib/questions/AgentsTools.PendingPathsStoreKeyFiles.decl.include|AgentsToolsPendingPathsStoreKeyFiles|1|@kept' \
		'sh-lib/questions/AgentsTools.PendingPaths.decl.include|AgentsToolsPendingPathsRecordRows|2|@one-off' \
		'sh-lib/board/AgentsTools.BoardHousekeeping.decl.include|AgentsToolsPendingAskHousekeeping|2|@housekeeping' \
		'sh-lib/questions/AgentsTools.PendingReplyRemindRun.decl.include|AgentsToolsPendingReplyRemindRun|1|@housekeeping' \
		'sh-lib/questions/AgentsTools.OpReadPendingReply.exec.include||1|@one-off' \
		'sh-lib/questions/AgentsTools.PendingReplyRecords.decl.include|AgentsToolsPendingReplyRecordsAnswersSeed|1|@one-off' \
		'sh-lib/questions/AgentsTools.RegistryPendingRepliesRows.decl.include|AgentsToolsRegistryPendingRepliesRows|1|@kept' \
		'sh-lib/undo/AgentsTools.UndoRecord.decl.include||1|@one-off' \
		'sh-lib/magic/AgentsTools.MagicPlanning.exec.include||1|@one-off' \
		'sh-lib/vault/AgentsTools.InternOpVaultAudit.exec.include||1|@one-off'
}

## The reader: a store walk however its path is written, each under the function it stands in.
## A comment line and a `type ... ||` load guard are none. A glob that names one file, and a `case`
## pattern that reads nothing, are none: they cost no process.
rigWalks(){ ## file (relative to the package)
	LC_ALL=C awk -v fileName="$1" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/session/AgentsHotPathWalks.awk" "$rigPackage/$1"
}

echo "-- 1. every walk of the tooling is on the list, as often as it says, with a named reason --"
rigList > "$rigTmp/list"
rigReasons > "$rigTmp/reasons"
( cd "$rigPackage" && find sh-lib sh-scripts -type f \( -name '*.include' -o -name '*.sh' -o -name '*.fn.sh' -o -name '*.awk' \) ! -name '*.keep' | LC_ALL=C sort ) > "$rigTmp/files"
rigAssert "control: the tooling's files are read, many of them" "$( [ "$( wc -l < "$rigTmp/files" | LC_ALL=C tr -d ' ' )" -ge 150 ] && echo many )" many
: > "$rigTmp/walks"
while IFS= read -r rigFile ; do
	rigWalks "$rigFile" >> "$rigTmp/walks"
done < "$rigTmp/files"
rigGuard="$( awk -F'|' -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/session/AgentsHotPathWalksGuard.awk" "$rigTmp/list" "$rigTmp/walks" | LC_ALL=C sort )"
rigAssert "every read of every run record is on the list, and every row stands in the code as often as it says" "${rigGuard:-none}" none
rigAssert "every row's reason is a named one" "$( awk -F'|' 'FNR == NR { namedReason[$1] = 1 ; next ; } { if ( ! ( $4 in namedReason ) ) badCount++ ; } END { print badCount + 0 ; }' "$rigTmp/reasons" "$rigTmp/list" )" 0
rigAssert "every named reason is used by a row" "$( awk -F'|' 'FNR == NR { usedReason[$4] = 1 ; next ; } { if ( ! ( $1 in usedReason ) ) badCount++ ; } END { print badCount + 0 ; }' "$rigTmp/list" "$rigTmp/reasons" )" 0
printf 'the debt: %s walk(s) on a call path, %s kept, %s behind an index, %s registry rebuilds, %s housekeeping, %s one-off\n' \
	"$( awk -F'|' '$4 == "@call-path" { hitCount += $3 ; } END { print hitCount + 0 ; }' "$rigTmp/list" )" \
	"$( awk -F'|' '$4 == "@kept" { hitCount += $3 ; } END { print hitCount + 0 ; }' "$rigTmp/list" )" \
	"$( awk -F'|' '$4 == "@fallback" { hitCount += $3 ; } END { print hitCount + 0 ; }' "$rigTmp/list" )" \
	"$( awk -F'|' '$4 == "@rebuild" { hitCount += $3 ; } END { print hitCount + 0 ; }' "$rigTmp/list" )" \
	"$( awk -F'|' '$4 == "@housekeeping" { hitCount += $3 ; } END { print hitCount + 0 ; }' "$rigTmp/list" )" \
	"$( awk -F'|' '$4 == "@one-off" { hitCount += $3 ; } END { print hitCount + 0 ; }' "$rigTmp/list" )"

echo "-- 2. control lines: the reader finds a walk in each store-path shape, the pending store among them, and no one-file glob or case pattern --"
mkdir -p "$rigTmp/probe/sh-lib"
cat > "$rigTmp/probe/sh-lib/Probe.include" <<'PROBE'
## a comment: grep -l x "$MMDAPP/.local/agents/spawned"/*/*.spawn.md
type AgentsToolsX > /dev/null 2>&1 || . "x"
ProbeSpawnedLiteral(){
	list="$( grep -l -x -F "session-id: $1" "$MMDAPP"/.local/agents/spawned/*/*.spawn.md 2> /dev/null )"
	for one in "$MMDAPP/.local/agents/spawned"/*/"$1.spawn.md" ; do : ; done
}
ProbeSpawnedCommandSub(){
	grep -l -x -F "session-id: $1" "$MMDAPP/.local/agents/spawned"/*/*.spawn.md 2> /dev/null
}
ProbeSpawnedInto(){
	for rec in "$MMDAPP/.local/agents/spawned"/*/*.spawn.md ; do : ; done
}
ProbeBoardInto(){
	for f in "$MDAT_DATA_ROOT/board"/review/*.md ; do : ; done
}
ProbeInboxCommandSub(){
	for f in "$MDAT_DATA_ROOT/inboxes/magic-coordinator/incoming"/*.md ; do : ; done
}
ProbeInboxCase(){
	case "$x" in inboxes/*/*) return 0 ;; esac
}
for top in "$MMDAPP/.local/agents/spawned"/*/*.spawn.md ; do : ; done
PROBE
rigProbe="$( rigPackage="$rigTmp/probe" rigWalks sh-lib/Probe.include | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )"
rigAssert "every store-path shape and the top level, none for the comment, the one-file glob or the inbox case" "$rigProbe" "sh-lib/Probe.include| sh-lib/Probe.include|ProbeBoardInto sh-lib/Probe.include|ProbeInboxCommandSub sh-lib/Probe.include|ProbeSpawnedCommandSub sh-lib/Probe.include|ProbeSpawnedInto sh-lib/Probe.include|ProbeSpawnedLiteral "
cat > "$rigTmp/probe/sh-lib/ProbeSkip.include" <<'PROBE'
ProbeSkip(){
	for one in "$x"/sessions/*/"$ref.md" ; do : ; done
	for one in "$x"/inboxes/*/processed/"$ref.md" ; do : ; done
	case "$y" in sessions/*/*) return 0 ;; esac
	case "$y" in .local/agents/spawned/*/*.spawn.md) ;; *) return 0 ;; esac
}
ProbeHit(){
	find "$MMDAPP/.local/agents/sessions" -maxdepth 2 -type d -name wait -mtime +7
}
ProbeStat(){
	stamp="$( LC_ALL=C stat -f '%m' "$MMDAPP/.local/agents/spawned" "$MMDAPP/.local/agents/spawned"/*/ 2> /dev/null )"
}
ProbeLs(){
	ls -d "$MDAT_DATA_ROOT/inboxes"/*/ > /dev/null
}
ProbeTest(){
	[ -d "$MMDAPP/.local/agents/sessions"/*/ ] || :
}
ProbeOneStat(){
	stamp="$( LC_ALL=C stat -f '%m' "$MMDAPP/.local/agents/spawned" "$MMDAPP/.local/agents/spawned/$1"/ 2> /dev/null )"
}
ProbeHelperCall(){
	AgentsSpawnedStoreNewestInto stamp "$MMDAPP"
}
PROBE
rigProbe="$( rigPackage="$rigTmp/probe" rigWalks sh-lib/ProbeSkip.include | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )"
rigAssert "a one-file sessions or inbox glob, a sessions case and a stat of one named folder read nothing; a find over the sessions store, a stat, ls or test over every folder of a store, and a call of the walking stamp are walks" "$rigProbe" "sh-lib/ProbeSkip.include|ProbeHelperCall sh-lib/ProbeSkip.include|ProbeHit sh-lib/ProbeSkip.include|ProbeLs sh-lib/ProbeSkip.include|ProbeStat sh-lib/ProbeSkip.include|ProbeTest "
cat > "$rigTmp/probe/sh-lib/ProbePending.include" <<'PROBE'
ProbePendingLiteral(){
	grep -q -x -F "thread-ts: $1" "$MMDAPP/.local/agents/pending"/*.md 2> /dev/null
}
ProbePendingClosed(){
	for f in "${MMDAPP:-/x}/.local/agents/pending/closed/"*.md ; do : ; done
}
ProbePendingRecursive(){
	grep -r -l -x -F --include='*.md' "item: $1" "$MMDAPP/.local/agents/pending" 2> /dev/null
}
ProbePendingFind(){
	find "$MMDAPP/.local/agents/pending" -maxdepth 1 -name '*.md'
}
ProbePendingVariable(){
	local probeStore="$MMDAPP/.local/agents/pending"
	for f in "$probeStore"/*.md ; do : ; done
}
ProbePendingWorkspace(){
	for f in "$probeAgents"/pending/*.set ; do : ; done
}
ProbePendingNone(){
	local noneStore="$MMDAPP/.local/agents/pending"
	[ -f "$noneStore/$1.md" ] || [ -f "$MMDAPP/.local/agents/pending/closed/$1.md" ] || :
	for f in "$MMDAPP/.local/agents/pending/$1"*.md ; do : ; done
	case "$f" in "$MMDAPP/.local/agents/pending/"*) : ;; esac
	stat -f '%m' "$noneStore" > /dev/null
}
ProbePendingScope(){
	for f in "$noneStore"/*.md ; do : ; done
}
PROBE
rigProbe="$( rigPackage="$rigTmp/probe" rigWalks sh-lib/ProbePending.include | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )"
rigAssert "the pending store: a glob of it or of closed/, a recursive grep, a find, a variable of the function and a workspace's pending/ are walks; one record, an id prefix, a case pattern, a stat of the store and a variable of another function are none" "$rigProbe" "sh-lib/ProbePending.include|ProbePendingClosed sh-lib/ProbePending.include|ProbePendingFind sh-lib/ProbePending.include|ProbePendingLiteral sh-lib/ProbePending.include|ProbePendingRecursive sh-lib/ProbePending.include|ProbePendingVariable sh-lib/ProbePending.include|ProbePendingWorkspace "

cat > "$rigTmp/probe/sh-lib/ProbeVault.include" <<'PROBE'
ProbeVaultPerRoot(){
	while IFS= read -r probeRoot ; do
		probeStore="${probeRoot%/}/.local/agents/team-data-root"
		[ -f "$probeStore/vault/$1.md" ] || continue
	done <<< "$( LocalToolsPlacesWorkspaceRoots "${MMDAPP%/}" with-rig )"
}
ProbeVaultOneStore(){
	[ -f "$MDAT_DATA_ROOT/vault/$1.md" ] || return 1
}
ProbeVaultPlainPath(){
	while IFS= read -r probeRoot ; do
		probePath="somewhere/else"
		[ -f "$probePath/$1.md" ] || continue
	done <<< "$( LocalToolsPlacesWorkspaceRoots "${MMDAPP%/}" with-rig )"
}
PROBE
rigProbe="$( rigPackage="$rigTmp/probe" rigWalks sh-lib/ProbeVault.include | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )"
rigAssert "a vault reached through the place roots is a walk; one workspace's own vault path, and a path built from no root, are none" "$rigProbe" "sh-lib/ProbeVault.include|ProbeVaultPerRoot "

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ HOT PATH WALKS CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  warn: a read of every run record stands in the tooling with no row saying why: a call path pays the record count each call" >&2
	echo "  fix:  take a kept list or an index (AgentsTools.StartedRecords.decl.include, the spawned-sessions registry, the children lists, AgentsToolsPendingPathsKeys), or add the row with its reason" >&2
	exit 1
fi
echo "HOT_PATH_WALKS: OK ($rigPass assertions, offline)"
