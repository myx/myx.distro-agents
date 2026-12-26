#!/usr/bin/env bash
## Behavioural check: the session permission index of a run that reads more than one grant store (AgentsToolsGrantsSessionText): its own, its coworking session's and that session's parent's. The stores reach AgentsGrantsSessionIndex.awk through the environment, since a -v value takes no newline in every awk.
## Held through the real paths, a served Write decided by the harness gate and the native PreToolUse hook (client-hooks/allow-granted-native-tool.sh, which decides by the session index alone): the index is built with a store row each; it decides by a grant in each store and sees a revoke in a joined one; a session grant given to the member's earlier run on the same item is a `runs` row of the restarted run's index, checked at the call and never another member's, item's or session's; the same for a run that started its own session; the awk reads one store named with -v as well.
## Offline: a fake curl first on PATH, a fake DistroAgentsConsole.sh, and the rig's own temp tree guarded on every call.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigLib="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigHarness="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsUniversalHarness.sh"
rigHook="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/client-hooks/allow-granted-native-tool.sh"
rigFixture="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
[ -f "$rigHarness" ] || rigRefuse "harness not found: $rigHarness"
[ -f "$rigHook" ] || rigRefuse "the native client's hook is missing: $rigHook"
[ -f "$rigFixture" ] || rigRefuse "the fake curl fixture is missing: $rigFixture"
## A spawn of this rig that is not waited for starts the control thread of its session, which the rig ends before its tree is removed.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionIndexJoinedStoresCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
## The hold file keeps a restarted run alive; without it every fake console ends at once.
trap 'rm -f "$rigTmp/hold" ; sleep 2 ; rigControlThreadsEnd "$rigTmp" ; chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data"
rigWs="$rigTmp/ws"
rigSpawned="$rigTmp/ws/.local/agents/spawned"
rigSessions="$rigTmp/ws/.local/agents/sessions"
mkdir -p \
	"$rigWs/.local/.agents" "$rigSpawned" "$rigSessions" "$rigTmp/bin" "$rigWs/ELSE" "$rigWs/COORD"
cp "$rigFixture" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "could not install the fake curl"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
for rigMember in magic-coordinator keeper-myx magic-tester ; do
	mkdir -p "$rigWs/.local/agents/members/$rigMember"
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigWs/.local/agents/members/$rigMember/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.basic.md"
done
## The coordinator's standing write, which it passes on in section 2.
printf 'magic-coordinator:ws:workspace:Edit(/%s/COORD/**)\n' "$rigWs" > "$rigWs/.local/agents/permissions.registry"
## The fake console: the vintage strings the proxy greps for, its stdin kept per spawn, running while the rig's hold file is there so a restarted run can be asked as a running one, and it marks its launch as a console does once its CLI runs (MDAT_SPAWN_LAUNCH_MARKER).
printf '#!/bin/sh\n## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli)\ncat >> "$RIG_TMP/console-in.$MDAT_SPAWN_SESSION_ID"\n[ -z "${MDAT_SPAWN_LAUNCH_MARKER:-}" ] || echo rig-cli > "$MDAT_SPAWN_LAUNCH_MARKER"\necho rig-child-output\nwhile [ -e "$RIG_TMP/hold" ] ; do sleep 1 ; done\nexit 0\n' > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"
rigHost="$( hostname -s 2> /dev/null )" || rigHost="unknown"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One command in the rig, guarded to its own trees, the fake curl first on PATH; extra environment as NAME=value words in rigEnv; output into <result>, rc into <result>.rc.
rigEnv=()
rigRun(){ ## result file, command...
	local runOut="$1" ; shift
	: > "$rigTmp/calls" ; : > "$rigTmp/bodies"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_SCENARIO="$rigTmp" "${rigEnv[@]+"${rigEnv[@]}"}" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			[ "$( command -v curl )" = "$RIG_TMP/bin/curl" ] || exit 98
			cd "$MMDAPP" && exec "$@"
		' rig "$@" > "$runOut" 2>&1
	printf '%s' "$?" > "$runOut.rc"
}
rigOp(){ ## result file, DistroAgentsTools.fn.sh args...
	rigRun "$1" bash "$rigFn" "${@:2}"
}
rigTool(){ ## result file, tool name, arguments JSON -- one served harness tool call
	printf '%s\n' "$3" > "$rigTmp/tool.args"
	rigRun "$1" bash -c 'exec bash "$0" --intern-tool "$1" < "$2"' "$rigHarness" "$2" "$rigTmp/tool.args"
}
rigItem(){ ## state, item stem, spawn-id
	rigOwnerBoardWrite $1 "$2.md" -- '---\ntype: dispatch\nowner: keeper-myx\nstatus: dispatch-started\nspawn-id: %s\n---\n\n# rig dispatch\n' "$3"
}
rigRecord(){ ## spawn-id, status, coworking session id, owner, item link line (may be empty), folder, parent session id (default none)
	{
		printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: %s\ntracking-name: %s\nhost: %s\nowner: %s\nstatus: %s\nsession-thread: CSES00001:1700000000.000100\n' \
			"$3" "$1" "${7:-none}" "$6" "$rigHost" "$4" "$2"
		[ -z "$5" ] || printf '%s\n' "$5"
		printf -- '---\n'
	} | rigOwnerStore AgentsSpawnRecordWrite "$1" "$6"
}
rigStatus(){ ## record file, new status
	local statusRun="${1##*/}" statusFolder="${1%/*}"
	LC_ALL=C sed "s/^status: .*\$/status: $2/" "$1" | rigOwnerStore AgentsSpawnRecordWrite "${statusRun%.spawn.md}" "${statusFolder##*/}"
}
rigWaitFor(){ ## seconds, test command...
	local waitLeft="$1" ; shift
	while ! "$@" && [ "$waitLeft" -gt 0 ] ; do sleep 1 ; waitLeft=$(( waitLeft - 1 )) ; done
}
## A served Write as one member's run: prints `written` when the file then holds the content, `refused <refusal id>` when the gate recorded a refusal, else `failed`.
rigWrite(){ ## member, session, path, content
	local rigWriteId
	rigEnv=( MDAT_SPAWN_AGENT="$1" MDAT_SPAWN_SESSION_ID="$2" )
	rigTool "$rigTmp/write.out" Write "{\"file_path\":\"$3\",\"content\":\"$4\"}"
	rigEnv=()
	if [ -f "$3" ] && [ "$(< "$3")" = "$4" ] ; then printf 'written' ; return 0 ; fi
	rigWriteId="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigTmp/write.out" | sed -n 1p )"
	if [ -n "$rigWriteId" ] ; then printf 'refused %s' "$rigWriteId" ; else printf 'failed' ; fi
}
## The refusal id of a served Write the gate refuses, or empty.
rigRefusalOf(){ ## member, session, path
	local refusalSaid
	refusalSaid="$( rigWrite "$1" "$2" "$3" rig-asked )" || refusalSaid=""
	case "$refusalSaid" in 'refused '*) printf '%s' "${refusalSaid#refused }" ;; esac
}
## How many times the last served call said its session index could not be built.
rigNotBuilt(){
	grep -c -F -- 'could not be built' "$rigTmp/write.out"
}
rigGrantOpen(){ ## approver, session, refusal id, kind -- prints the GRANT line's kind, or empty
	rigOp "$rigTmp/open.out" --intern-op-permission-grant-open "$1" --session-id "$2" --refusal-id "$3" --kind "$4"
	LC_ALL=C sed -n 's/^GRANT: \([a-z]*\) .*$/\1/p' "$rigTmp/open.out" | sed -n 1p
}
## The native client's PreToolUse hook asked about a Write, as one member's run, deciding by the session index alone: `allow <what admitted it>`, `none` when no row does, else `deny`.
rigHookWrite(){ ## member, session, path
	local hookOut
	printf '{"session_id":"%s","cwd":"%s","hook_event_name":"PreToolUse","tool_name":"Write","tool_input":{"file_path":"%s","content":"rig"}}' "$2" "$rigWs" "$3" > "$rigTmp/hook.in"
	hookOut="$( env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH=/usr/bin:/bin:/usr/sbin:/sbin MMDAPP="$rigWs" MDAT_DATA_ROOT="${rigHookData-$rigData}" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SPAWN_AGENT="$1" MDAT_SPAWN_SESSION_ID="$2" bash "$rigHook" < "$rigTmp/hook.in" 2> "$rigTmp/hook.err" )" || :
	case "$hookOut" in
		'') printf 'none' ;;
		*'"permissionDecision": "allow"'*) printf 'allow %s' "$( printf '%s\n' "$hookOut" | LC_ALL=C sed -n "s/.*\"permissionDecisionReason\": \"granted to $1: \\(.*\\)\"\$/\\1/p" )" ;;
		*) printf 'deny' ;;
	esac
}
## One kind of rows of a run's session index, its fields after the first joined by `|`, a `;` after each row.
rigRows(){ ## session, member, kind
	awk -F'\t' -v rowKind="$3" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/grants/AgentsSessionIndexKindRows.awk" "$rigSessions/$1/permissions.$2.index" 2> /dev/null
}
## The runs rows of a run's session index without their pattern: tool|grant|item|coworking session store, a `;` after each.
rigRunsRows(){ ## session, member
	awk -F'\t' '$1 == "runs" { printf "%s|%s|%s|%s;", $2, $4, $5, $6 ; }' "$rigSessions/$1/permissions.$2.index" 2> /dev/null
}
## The item returned from review by the coordinator: the run its return started, by its spawn id.
rigReturn(){ ## item stem, sandbox folder, spawn ids known so far (space-separated)
	local returnRecord returnId
	rigOp "$rigTmp/return.out" --return-review --team-member magic-coordinator "$1" --message "redo the rig step"
	for returnRecord in "$rigSpawned/$2"/*.spawn.md ; do
		[ -f "$returnRecord" ] || continue
		returnId="${returnRecord##*/}" ; returnId="${returnId%.spawn.md}"
		case " $3 " in *" $returnId "*) continue ;; esac
		printf '%s' "$returnId"
		return 0
	done
}

## ---------------------------------------------------------------- the index of a run that joined a session
echo "-- 1. a run that joined a coworking session reads its own store, its session's and its parent's: its session index is built --"
## rig-cow and rig-up are root sessions with no spawn record; the coordinator's run and keeper-myx's both joined rig-cow and were spawned from rig-up.
rigItemA="dispatch-20261012T1200Z-index-a"
rigFileA="$rigWs/ELSE/a.txt"
rigRecord rig-coord spawn-started rig-cow magic-coordinator "" trk-rig-coord rig-up
rigRecord rig-run-1 spawn-started rig-cow keeper-myx "spawns: $rigItemA" trk-rig-a rig-up
rigItem running "$rigItemA" rig-run-1
rigIdA="$( rigRefusalOf keeper-myx rig-run-1 "$rigFileA" )"
[ -n "$rigIdA" ] || { cat "$rigTmp/write.out" >&2 ; rigRefuse "the harness gate recorded no refusal for the rig's Write" ; }
rigAssert "the gate's call says nothing of an index that could not be built" "$( rigNotBuilt )" 0
rigAssert "the index is there, in the run's own store"     "$( [ -f "$rigSessions/rig-run-1/permissions.keeper-myx.index" ] && printf built || printf absent )" built
rigAssert "the coworking session's store and its parent's each record the run as joining them" "$( cat "$rigSessions/rig-cow/grants.joined" "$rigSessions/rig-up/grants.joined" 2> /dev/null | LC_ALL=C tr '\n' ';' )" "$rigSessions/rig-run-1;$rigSessions/rig-run-1;"
rigIdLate="$( rigRefusalOf keeper-myx rig-run-1 "$rigWs/ELSE/late.txt" )"
[ -n "$rigIdLate" ] || rigRefuse "the harness gate recorded no refusal for the rig's other Write"

## ---------------------------------------------------------------- a grant in each store
echo "-- 2. the index decides by a grant in each store, and sees a revoke in a joined store --"
rigAssert "control: nothing admits the refused call yet"   "$( rigHookWrite keeper-myx rig-run-1 "$rigFileA" )" none
rigAssert "allowed for the session: a grant in its own store" "$( rigGrantOpen human-owner rig-run-1 "$rigIdA" session )" session
rigAssert "the index admits the call, by that grant"       "$( rigHookWrite keeper-myx rig-run-1 "$rigFileA" )" "allow session $rigIdA"
rigAssert "and the served Write goes through, no error line" "$( rigWrite keeper-myx rig-run-1 "$rigFileA" own-store ):$( rigNotBuilt )" written:0
## The coordinator holds a standing write under COORD/ and passes on one file in the coworking session it works in, one in the session both runs were spawned from.
rigPass(){ ## path, session -- the reference of the pass, or empty
	rigEnv=( MDAT_SPAWN_AGENT=magic-coordinator MDAT_SPAWN_SESSION_ID=rig-coord )
	rigOp "$rigTmp/pass.out" --pass-permission --team-member magic-coordinator --to keeper-myx --tool Write --target "$1" --kind session --session-id "$2"
	rigEnv=()
	LC_ALL=C sed -n 's/^GRANT: session \(pass-[0-9a-f-]*\)$/\1/p' "$rigTmp/pass.out" | sed -n 1p
}
rigPassCow="$( rigPass "$rigWs/COORD/cow.txt" rig-coord )"
[ -n "$rigPassCow" ] || { cat "$rigTmp/pass.out" >&2 ; rigRefuse "the coordinator's pass for the coworking session was not written" ; }
rigAssert "a write passed for the coworking session is kept in that session's store" "$( grep -c -F -- ":$rigPassCow" "$rigSessions/rig-cow/grants" 2> /dev/null )" 1
rigAssert "the index admits it, by that grant"             "$( rigHookWrite keeper-myx rig-run-1 "$rigWs/COORD/cow.txt" )" "allow session $rigPassCow"
rigPassUp="$( rigPass "$rigWs/COORD/up.txt" rig-up )"
[ -n "$rigPassUp" ] || { cat "$rigTmp/pass.out" >&2 ; rigRefuse "the coordinator's pass for the parent session was not written" ; }
rigAssert "one passed for the session that spawned both is kept in the parent's store" "$( grep -c -F -- ":$rigPassUp" "$rigSessions/rig-up/grants" 2> /dev/null )" 1
rigAssert "the index admits it too"                        "$( rigHookWrite keeper-myx rig-run-1 "$rigWs/COORD/up.txt" )" "allow session $rigPassUp"
rigAssert "the served Writes go through"                   "$( rigWrite keeper-myx rig-run-1 "$rigWs/COORD/cow.txt" cow-store ):$( rigWrite keeper-myx rig-run-1 "$rigWs/COORD/up.txt" parent-store )" written:written
rigAssert "a file no grant names is not admitted"          "$( rigHookWrite keeper-myx rig-run-1 "$rigWs/COORD/none.txt" )" none
## A revoke touches the store that holds the grant, and no other: the index is rebuilt because it lists that store.
## A revoke that names no session finds the stores through the sessions registry.
rigOp "$rigTmp/indices.out" --make-harness-indices spawned-sessions
rigOp "$rigTmp/revoke.out" --intern-op-permission-revoke "$rigPassCow"
rigAssert "the pass is revoked, in the coworking session's store" "$(< "$rigTmp/revoke.out.rc"):$( LC_ALL=C grep -c -x "REVOKED: $rigPassCow" "$rigTmp/revoke.out" ):$( [ -f "$rigSessions/rig-cow/revoked/$rigPassCow" ] && printf marker || printf none )" 0:1:marker
rigAssert "the index no longer admits it"                  "$( rigHookWrite keeper-myx rig-run-1 "$rigWs/COORD/cow.txt" )" none
rigAssert "nor does the gate"                              "$( rigWrite keeper-myx rig-run-1 "$rigWs/COORD/cow.txt" after-revoke | sed 's/ .*//' ):$(< "$rigWs/COORD/cow.txt")" refused:cow-store
rigAssert "the grants of the other two stores still stand" "$( rigHookWrite keeper-myx rig-run-1 "$rigFileA" ):$( rigHookWrite keeper-myx rig-run-1 "$rigWs/COORD/up.txt" )" "allow session $rigIdA:allow session $rigPassUp"

## ---------------------------------------------------------------- the restarted run
echo "-- 3. the session grant of the member's earlier run is a runs row of the restarted run's index --"
rigStatus "$rigSpawned/trk-rig-a/rig-run-1.spawn.md" spawn-succeeded
rigOwnerBoardReady || rigRefuse "the board could not be made ready to be written"
rigOwnerBoardMove running review "$rigItemA.md" || rigRefuse "the item could not be moved to review"
: > "$rigTmp/hold"
rigRun2="$( rigReturn "$rigItemA" trk-rig-a "rig-run-1" )"
[ -n "$rigRun2" ] || { cat "$rigTmp/return.out" >&2 ; rigRefuse "the return started no new run" ; }
rigWaitFor 20 test -s "$rigTmp/console-in.$rigRun2"
## A restart takes its session's own name (the record is <session-id>.spawn.md), so its store is the session's: the passes are there, its own grant is not.
rigAssert "control: a new run, in the same coworking session, on the same item, with no grant of its own" \
	"$( [ "$rigRun2" != rig-run-1 ] && printf new ):$( grep -c -x 'session-id: rig-cow' "$rigSpawned/trk-rig-a/$rigRun2.spawn.md" ):$( LC_ALL=C grep -c -x "spawned-by: $rigItemA" "$rigSpawned/trk-rig-a/$rigRun2.spawn.md" ):$( grep -c -F -- ":$rigIdA" "$rigSessions/$rigRun2/grants" 2> /dev/null )" new:1:1:0
## A second on, so the index built next is strictly newer than every grant and stays current.
sleep 1
rigAssert "the restarted run's index admits the call, by the grant its earlier run was given" "$( rigHookWrite keeper-myx "$rigRun2" "$rigFileA" )" "allow session $rigIdA"
rigAssert "it is a runs row: the grant and the item, the restarted run being the session itself" "$( rigRunsRows "$rigRun2" keeper-myx )" "Write|$rigIdA|$rigItemA|-;"
rigAssert "and the earlier run's store records it as joined, so a change there rewrites its index" "$( grep -c -x -F -- "$rigSessions/$rigRun2" "$rigSessions/rig-run-1/grants.joined" 2> /dev/null )" 1
## Its end is checked at the call: the session's end and the item's close touch no store.
sleep 1 ; : > "$rigTmp/marker" ; sleep 1
mkdir -p "$rigSessions/rig-cow" && : > "$rigSessions/rig-cow/ended"
rigAssert "an end marker beside the live record of the restarted run ends nothing: still admitted" \
	"$( rigHookWrite keeper-myx "$rigRun2" "$rigFileA" ):$( [ "$rigSessions/$rigRun2/permissions.keeper-myx.index" -nt "$rigTmp/marker" ] && printf rebuilt || printf kept )" "allow session $rigIdA:kept"
rm -f "$rigSessions/rig-cow/ended"
rigAssert "control: the session running again, admitted"   "$( rigHookWrite keeper-myx "$rigRun2" "$rigFileA" )" "allow session $rigIdA"
rigOwnerBoardReady || rigRefuse "the board could not be made ready to be written"
rigOwnerBoardMove running processed "$rigItemA.md" || rigRefuse "the item could not be moved to processed"
rigAssert "the item closed: not admitted, the index as it stood" \
	"$( rigHookWrite keeper-myx "$rigRun2" "$rigFileA" ):$( [ "$rigSessions/$rigRun2/permissions.keeper-myx.index" -nt "$rigTmp/marker" ] && printf rebuilt || printf kept )" none:kept
rigOwnerBoardReady || rigRefuse "the board could not be made ready to be written"
rigOwnerBoardMove processed running "$rigItemA.md" || rigRefuse "the item could not be moved to running"
rigAssert "control: the item open again, admitted"         "$( rigHookWrite keeper-myx "$rigRun2" "$rigFileA" )" "allow session $rigIdA"
rigAssert "the served Write goes through, no error line"   "$( rigWrite keeper-myx "$rigRun2" "$rigFileA" second-run ):$( rigNotBuilt )" written:0
## An allow answered after the restart is written to the earlier run's store, which the index lists.
rigAssert "control: the earlier run's other refused call is not admitted yet" "$( rigHookWrite keeper-myx "$rigRun2" "$rigWs/ELSE/late.txt" )" none
rigAssert "an allow answered after the restart is joined"  "$( rigGrantOpen human-owner rig-run-1 "$rigIdLate" session ):$( rigHookWrite keeper-myx "$rigRun2" "$rigWs/ELSE/late.txt" )" "session:allow session $rigIdLate"
## Never beyond the member's own runs on that item in that session.
rigItemB="dispatch-20261012T1200Z-index-b"
rigItem running "$rigItemB" rig-run-b
rigRecord rig-run-other spawn-started rig-cow magic-tester "spawned-by: $rigItemA" trk-rig-other
rigRecord rig-run-b spawn-started rig-cow keeper-myx "spawned-by: $rigItemB" trk-rig-b
rigRecord rig-run-c spawn-started rig-cow-2 keeper-myx "spawned-by: $rigItemA" trk-rig-c
rigAssert "another member's run on the same item: not admitted, no runs row" "$( rigHookWrite magic-tester rig-run-other "$rigFileA" ):$( rigRunsRows rig-run-other magic-tester )" "none:"
rigAssert "the same member's run on another item: the same" "$( rigHookWrite keeper-myx rig-run-b "$rigFileA" ):$( rigRunsRows rig-run-b keeper-myx )" "none:"
rigAssert "the same member's run on that item in another session: the same" "$( rigHookWrite keeper-myx rig-run-c "$rigFileA" ):$( rigRunsRows rig-run-c keeper-myx )" "none:"
rigAssert "control: their indices were built"              "$( for rigOne in rig-run-other/permissions.magic-tester rig-run-b/permissions.keeper-myx rig-run-c/permissions.keeper-myx ; do [ -f "$rigSessions/$rigOne.index" ] && printf built || printf absent ; printf ' ' ; done )" "built built built "
rigOp "$rigTmp/revoke.out" --intern-op-permission-revoke "$rigIdA" --session-id "$rigRun2"
rigAssert "revoked by its id, named by the restarted run"  "$(< "$rigTmp/revoke.out.rc"):$( LC_ALL=C grep -c -x "REVOKED: $rigIdA" "$rigTmp/revoke.out" )" 0:1
rigAssert "revoked: not admitted, its row gone"            "$( rigHookWrite keeper-myx "$rigRun2" "$rigFileA" ):$( rigRunsRows "$rigRun2" keeper-myx )" "none:Write|$rigIdLate|$rigItemA|-;"
rigAssert "nor is the served Write"                        "$( rigWrite keeper-myx "$rigRun2" "$rigFileA" after-revoke | sed 's/ .*//' ):$(< "$rigFileA")" refused:second-run
rigAssert "the other grant of that run still stands"       "$( rigHookWrite keeper-myx "$rigRun2" "$rigWs/ELSE/late.txt" )" "allow session $rigIdLate"
rm -f "$rigTmp/hold"
rigWaitFor 40 test -f "$rigData/board/review/$rigItemA.md"

## ---------------------------------------------------------------- a session the first run started
echo "-- 4. a run that started its own session: its grant is a runs row with no session to end it --"
rigItemL="dispatch-20261012T1200Z-index-l"
rigFileL="$rigWs/ELSE/l.txt"
rigRecord rig-lone-1 spawn-started rig-lone-1 keeper-myx "spawns: $rigItemL" trk-rig-l
rigItem running "$rigItemL" rig-lone-1
rigIdL="$( rigRefusalOf keeper-myx rig-lone-1 "$rigFileL" )"
[ -n "$rigIdL" ] || rigRefuse "the harness gate recorded no refusal for the lone run's Write"
rigAssert "allowed for the session, and admitted by its own index" "$( rigGrantOpen human-owner rig-lone-1 "$rigIdL" session ):$( rigHookWrite keeper-myx rig-lone-1 "$rigFileL" )" "session:allow session $rigIdL"
## With no data root the gate binds nothing to an item, so an index built then holds the session row of the running run.
rm -f "$rigSessions/rig-lone-1/permissions.keeper-myx.index"
rigAssert "no data root: an index built then admits by the session grant, as the gate does" "$( rigHookData= rigHookWrite keeper-myx rig-lone-1 "$rigFileL" )" "allow session $rigIdL"
rm -f "$rigSessions/rig-lone-1/permissions.keeper-myx.index"
rigStatus "$rigSpawned/trk-rig-l/rig-lone-1.spawn.md" spawn-succeeded
rigOwnerBoardReady || rigRefuse "the board could not be made ready to be written"
rigOwnerBoardMove running review "$rigItemL.md" || rigRefuse "the item could not be moved to review"
: > "$rigTmp/hold"
rigReturn "$rigItemL" trk-rig-l "rig-lone-1" > /dev/null
## The lone run's session has its own name, so its restart writes the same record again.
rigLone2=rig-lone-1
[ "$( LC_ALL=C grep -c "^RETURN: restarted keeper-myx on $rigItemL" "$rigTmp/return.out" )" = 1 ] || { cat "$rigTmp/return.out" >&2 ; rigRefuse "the return of the lone run started no new run" ; }
rigWaitFor 20 test -s "$rigTmp/console-in.$rigLone2"
rigAssert "control: the new run joined the session its first run started" "$( grep -c -x 'session-id: rig-lone-1' "$rigSpawned/trk-rig-l/$rigLone2.spawn.md" )" 1
rigAssert "its index admits the call, by that grant"       "$( rigHookWrite keeper-myx "$rigLone2" "$rigFileL" )" "allow session $rigIdL"
rigAssert "a runs row that names no session"               "$( rigRunsRows "$rigLone2" keeper-myx )" "Write|$rigIdL|$rigItemL|-;"
rigAssert "and no session row: its own store's session grants are held by the item" "$( rigRows "$rigLone2" keeper-myx session )" ""
## The rows below take the lone run as ended with its item open: the restarted run is let end, its first record written again.
rm -f "$rigTmp/hold"
rigWaitFor 40 test -f "$rigData/board/review/$rigItemL.md"
rigRecord rig-lone-1 spawn-succeeded rig-lone-1 keeper-myx "spawns: $rigItemL" trk-rig-l
rigOwnerBoardReady || rigRefuse "the board could not be made ready to be written"
rigOwnerBoardMove review running "$rigItemL.md" || rigRefuse "the item could not be moved to running"
## The session rows of a member's permission list naming one of two grants, as ref:ending, a `;` after each.
rigListed(){ ## ref, ref, --session-id and its value (optional)
	rigOp "$rigTmp/list.out" --intern-op-permission-list keeper-myx "${@:3}"
	awk -F'\t' -v refOne="$1" -v refTwo="$2" '$1 == "session" { split( $5, byPart, " " ) ; if ( byPart[1] == refOne || byPart[1] == refTwo ) print byPart[1] ":" $6 ; }' "$rigTmp/list.out" | LC_ALL=C sort -u | LC_ALL=C tr '\n' ';'
}
rigIdOnceL="$( rigRefusalOf keeper-myx rig-lone-1 "$rigWs/ELSE/l-once.txt" )"
[ -n "$rigIdOnceL" ] || rigRefuse "the harness gate recorded no refusal for the lone run's second Write"
rigAssert "a lone run's Allow once is admitted by its own index" "$( rigGrantOpen human-owner rig-lone-1 "$rigIdOnceL" once ):$( rigHookWrite keeper-myx rig-lone-1 "$rigWs/ELSE/l-once.txt" )" "once:allow once $rigIdOnceL"
## A second run joins the session the lone run started: two stores bound to the one item.
rigRecord rig-lone-join spawn-started rig-lone-1 keeper-myx "spawns: $rigItemL" trk-rig-l-join
rigIdJ="$( rigRefusalOf keeper-myx rig-lone-join "$rigWs/ELSE/j.txt" )"
rigIdOnceJ="$( rigRefusalOf keeper-myx rig-lone-1 "$rigWs/ELSE/j-once.txt" )"
[ -n "$rigIdJ" ] && [ -n "$rigIdOnceJ" ] || rigRefuse "the harness gate recorded no refusal for the joining run's Writes"
rigAssert "the joining run holds its own grant and the earlier run's" "$( rigGrantOpen human-owner rig-lone-join "$rigIdJ" session ):$( rigHookWrite keeper-myx rig-lone-join "$rigWs/ELSE/j.txt" ):$( rigHookWrite keeper-myx rig-lone-join "$rigFileL" )" "session:allow session $rigIdJ:allow session $rigIdL"
rigAssert "each as a runs row of the item"                 "$( rigRunsRows rig-lone-join keeper-myx )" "Write|$rigIdJ|$rigItemL|-;Write|$rigIdL|$rigItemL|-;"
rigAssert "and neither as a session row"                   "$( rigRows rig-lone-join keeper-myx session )" ""
rigAssert "an Allow once in the joined session's store reaches it" "$( rigGrantOpen human-owner rig-lone-1 "$rigIdOnceJ" once ):$( rigHookWrite keeper-myx rig-lone-join "$rigWs/ELSE/j-once.txt" )" "once:allow once $rigIdOnceJ"
rigWhile="while item $rigItemL is open"
rigBoth="$( printf '%s\n' "$rigIdJ:$rigWhile" "$rigIdL:$rigWhile" | LC_ALL=C sort | LC_ALL=C tr '\n' ';' )"
rigOp "$rigTmp/indices.out" --make-harness-indices spawned-sessions
rigAssert "item open: the run's list and the list over every session end both by the item" "$( rigListed "$rigIdL" "$rigIdJ" --session-id rig-lone-join )|$( rigListed "$rigIdL" "$rigIdJ" )" "$rigBoth|$rigBoth"
rigOwnerBoardReady || rigRefuse "the board could not be made ready to be written"
rigOwnerBoardMove running processed "$rigItemL.md" || rigRefuse "the item could not be moved to processed"
rigAssert "until the item is closed"                       "$( rigHookWrite keeper-myx "$rigLone2" "$rigFileL" )" none
rigAssert "item closed: the joining run is admitted by neither" "$( rigHookWrite keeper-myx rig-lone-join "$rigWs/ELSE/j.txt" ):$( rigHookWrite keeper-myx rig-lone-join "$rigFileL" )" none:none
rigAssert "and no list shows either grant"                 "$( rigListed "$rigIdL" "$rigIdJ" --session-id rig-lone-1 )|$( rigListed "$rigIdL" "$rigIdJ" --session-id rig-lone-join )|$( rigListed "$rigIdL" "$rigIdJ" )" "||"
rigOwnerBoardReady || rigRefuse "the board could not be made ready to be written"
rigOwnerBoardMove processed running "$rigItemL.md" || rigRefuse "the item could not be moved to running"
rm -f "$rigTmp/hold"
rigWaitFor 40 test -f "$rigData/board/review/$rigItemL.md"

## ---------------------------------------------------------------- the awk's own inputs
echo "-- 5. the awk reads its stores from the environment, and one store named with -v --"
printf 'myx.distro grants.index 1\trig\n' > "$rigTmp/awk.index"
rigAwkStores(){ ## awk arguments... -- the store rows it prints, a `;` after each, then its rc
	LC_ALL=C awk -v memberName=keeper-myx -v headerLine=rig-header "$@" -f "$rigLib/grants/AgentsGrantsPattern.awk" -f "$rigLib/grants/AgentsGrantsSessionIndex.awk" "$rigTmp/awk.index" 2> "$rigTmp/awk.err" \
		| awk -F'\t' '$1 == "store" { printf "%s;", $2 ; }'
	printf 'rc=%s' "${PIPESTATUS[0]}"
}
rigAssert "two stores, in the environment"                 "$( agentsGrantsStores="/rig/s1"$'\n'"/rig/s2" rigAwkStores )" "/rig/s1;/rig/s2;rc=0"
rigAssert "one store, named with -v"                       "$( rigAwkStores -v storeDirs=/rig/one )" "/rig/one;rc=0"
rigAssert "no store named: an index with no store row"     "$( rigAwkStores )" "rc=0"
## The list over every session names a run's item as the gate does: `spawns:` before `spawned-by:`, whatever the registry's item column holds.
mkdir -p "$rigTmp/runs/trk-both"
printf -- '---\nowner: keeper-myx\nsession-id: rig-cow\nspawned-by: dispatch-by\nspawns: dispatch-spawns\n---\n' > "$rigTmp/runs/trk-both/rig-both.spawn.md"
printf 'trk-both\trig-cow\t-\t-\tkeeper-myx\t-\t-\trig-both\t-\t-\t-\t-\t-\t-\t-\t-\t-\tdispatch-by\n' > "$rigTmp/runs.registry"
rigAssert "a run naming both items works its spawns: one"  "$( LC_ALL=C awk -v memberName=keeper-myx -v spawnedDir="$rigTmp/runs" -f "$rigLib/grants/AgentsGrantsMemberRuns.awk" "$rigTmp/runs.registry" )" "$( printf 'run\trig-both\tdispatch-spawns\trig-cow' )"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SESSION INDEX JOINED STORES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_INDEX_JOINED_STORES: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
