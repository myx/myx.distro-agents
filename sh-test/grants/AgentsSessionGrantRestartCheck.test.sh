#!/usr/bin/env bash
## Behavioural check: a session grant survives a restart (AgentsToolsGrantsItemRuns, AgentsTools.Grants.decl.include). An allow for the session is given to one run of a member; a review return starts that run again under a new spawn id, and what was allowed holds for every run of the same member on the same board item in the same coworking session, until the item is closed or that session ends, and never for another member, another item or another session.
## Proved through the real path: a served Write refused by the harness gate and recorded, the grant opened on that refusal, the item returned by `--return-review`, the spawn proxy starting the new run, and that run's served Write decided by the gate's own grant read (`--intern-op-permission-grant-read`).
## Offline: a fake `curl` first on PATH logs each Slack call and opens no socket; a fake DistroAgentsConsole.sh stands in for the CLI; the board, sandboxes and workspace are this rig's own temp tree, guarded on every call.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
for rigHarness in "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsUniversalHarness.sh ; do break ; done

[ -x "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: dispatcher not found:" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "-- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigHarness" ] || { echo "⛔ ERROR: harness not found: $rigHarness -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh" ] || { echo "⛔ ERROR: the fake curl fixture is missing:" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh" "-- refusing to report a result" >&2 ; exit 1 ; }
## A spawn of this rig that is not waited for starts the control thread of its session, a detached process that outlives this check: the rig ends it before its tree is removed.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || { echo "⛔ ERROR: the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionGrantRestartCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
## The hold file keeps a restarted run alive; without it every fake console ends at once.
trap 'rm -f "$rigTmp/hold" ; sleep 2 ; rigControlThreadsEnd "$rigTmp" ; chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data"
rigWs="$rigTmp/ws"
rigSpawned="$rigWs/.local/agents/spawned"
rigSessions="$rigWs/.local/agents/sessions"
mkdir -p \
	"$rigWs/.local/.agents" "$rigSpawned" "$rigSessions" "$rigTmp/bin" "$rigWs/ELSE"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || { echo "⛔ ERROR: could not install the fake curl -- refusing to report a result" >&2 ; exit 1 ; }
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
for rigMember in magic-coordinator keeper-myx magic-tester ; do
	mkdir -p "$rigWs/.local/agents/members/$rigMember"
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigWs/.local/agents/members/$rigMember/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.basic.md"
done
## The fake console: the vintage strings the proxy greps for; its stdin kept per spawn; it runs while the rig's hold file is there, so a restarted run can be asked as a running one, and it marks its launch as a console does once its CLI runs (MDAT_SPAWN_LAUNCH_MARKER).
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
	local runOut="$1"
	: > "$rigTmp/calls" ; : > "$rigTmp/bodies"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_SCENARIO="$rigTmp" "${rigEnv[@]+"${rigEnv[@]}"}" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			[ "$( command -v curl )" = "$RIG_TMP/bin/curl" ] || exit 98
			cd "$MMDAPP" && exec "$@"
		' rig "${@:2}" > "$runOut" 2>&1
	printf '%s' "$?" > "$runOut.rc"
}
rigRecord(){ ## spawn-id, status, coworking session id, owner, item link line (may be empty), folder
	mkdir -p "$rigSpawned/$6"
	printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\ntracking-name: %s\nhost: %s\nowner: %s\nstatus: %s\nsession-thread: CSES00001:1700000000.000100\n%s---\n' \
		"$3" "$1" "$6" "$rigHost" "$4" "$2" "${5:+$5
}" > "$rigSpawned/$6/$1.spawn.md"
}
rigLoc(){ ## item stem -- the board state holding it, or not-found
	local stateDir
	for stateDir in "$rigData"/board/*/ ; do
		[ ! -f "$stateDir$1.md" ] || { basename "$stateDir" ; return 0 ; }
	done
	printf 'not-found'
}
rigWaitFor(){ ## seconds, test command...
	local waitLeft="$1"
	while ! "${@:2}" && [ "$waitLeft" -gt 0 ] ; do sleep 1 ; waitLeft=$(( waitLeft - 1 )) ; done
}
## A served Write as one member's run: prints `written` when the file then holds the content, `refused <refusal id>` when the gate recorded a refusal, else `failed`.
rigWrite(){ ## member, session, path, content
	local writeId
	rigEnv=( MDAT_SPAWN_AGENT="$1" MDAT_SPAWN_SESSION_ID="$2" )
	printf '%s\n' "{\"file_path\":\"$3\",\"content\":\"$4\"}" > "$rigTmp/tool.args"
	rigRun "$rigTmp/write.out" bash -c 'exec bash "$0" --intern-tool "$1" < "$2"' "$rigHarness" Write "$rigTmp/tool.args"
	rigEnv=()
	if [ -f "$3" ] && [ "$( < "$3" )" = "$4" ] ; then printf 'written' ; return 0 ; fi
	writeId="$( LC_ALL=C sed -n '/^REFUSAL-ID: refusal-[0-9a-f-]*$/{s/^REFUSAL-ID: //p;q;}' "$rigTmp/write.out" )" || writeId=""
	if [ -n "$writeId" ] ; then printf 'refused %s' "$writeId" ; else printf 'failed' ; fi
}
## The refusal id of a served Write the gate refuses, or empty.
rigRefusalOf(){ ## member, session, path
	local refusalSaid
	refusalSaid="$( rigWrite "$1" "$2" "$3" rig-asked )" || refusalSaid=""
	case "$refusalSaid" in 'refused '*) printf '%s' "${refusalSaid#refused }" ;; esac
}
rigGrantOpen(){ ## approver, session, refusal id, kind -- prints the GRANT line's kind, or empty
	rigRun "$rigTmp/open.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-open "$1" --session-id "$2" --refusal-id "$3" --kind "$4"
	LC_ALL=C sed -n '/^GRANT: [a-z]* /{s/^GRANT: \([a-z]*\) .*$/\1/p;q;}' "$rigTmp/open.out"
}
rigGrantRead(){ ## member, session, path -- prints the kind a Write there is granted by, or empty
	rigRun "$rigTmp/read.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-grant-read "$1" --session-id "$2" --tool Write --target "$3"
	LC_ALL=C sed -n '/^GRANT: [a-z]* /{s/^GRANT: \([a-z]*\) .*$/\1/p;q;}' "$rigTmp/read.out"
}
## The item returned from review by the coordinator: the run its return started, by its spawn id.
rigReturn(){ ## item stem, sandbox folder, spawn ids known so far (space-separated)
	local returnRecord returnId
	rigRun "$rigTmp/return.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --return-review --team-member magic-coordinator "$1" --message "redo the rig step"
	for returnRecord in "$rigSpawned/$2"/*.spawn.md ; do
		[ -f "$returnRecord" ] || continue
		returnId="${returnRecord##*/}" ; returnId="${returnId%.spawn.md}"
		case " $3 " in *" $returnId "*) continue ;; esac
		printf '%s' "$returnId"
		return 0
	done
}

echo "-- a session grant is given to one run: its refused Write is allowed for the session --"
## The coworking session rig-cow is a root session: no spawn record, ended by its own marker.
rigItemA="dispatch-20261011T1200Z-grant-a"
rigFileA="$rigWs/ELSE/a.txt"
rigRecord rig-run-1 spawn-started rig-cow keeper-myx "spawns: $rigItemA" trk-rig-a
rigOwnerBoardWrite running "$rigItemA.md" -- '---\ntype: dispatch\nowner: keeper-myx\nstatus: dispatch-started\nspawn-id: %s\n---\n\n# rig dispatch\n' rig-run-1
rigIdA="$( rigRefusalOf keeper-myx rig-run-1 "$rigFileA" )"
[ -n "$rigIdA" ] || { cat "$rigTmp/write.out" >&2 ; { echo "⛔ ERROR: the harness gate recorded no refusal for the rig's Write -- refusing to report a result" >&2 ; exit 1 ; } ; }
rigIdLate="$( rigRefusalOf keeper-myx rig-run-1 "$rigWs/ELSE/late.txt" )"
rigIdOnce="$( rigRefusalOf keeper-myx rig-run-1 "$rigWs/ELSE/once.txt" )"
[ -n "$rigIdLate" ] && [ -n "$rigIdOnce" ] || { echo "⛔ ERROR: the harness gate recorded no refusal for the rig's other Writes -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "nothing is granted before the answer"           "$( rigGrantRead keeper-myx rig-run-1 "$rigFileA" )" ""
rigAssert "the human-owner allows it for the session"      "$( rigGrantOpen human-owner rig-run-1 "$rigIdA" session )" session
rigAssert "it is kept in that run's own store"             "$( grep -c -F -- ":$rigIdA" "$rigSessions/rig-run-1/grants" 2> /dev/null )" 1
rigAssert "the run's call goes through"                    "$( rigWrite keeper-myx rig-run-1 "$rigFileA" first-run )" written

echo "-- the item is returned, the run restarted under a new id: the same call goes through --"
LC_ALL=C sed -i.bak "s/^status: .*\$/status: spawn-succeeded/" "$rigSpawned/trk-rig-a/rig-run-1.spawn.md" && rm -f "$rigSpawned/trk-rig-a/rig-run-1.spawn.md.bak"
rigOwnerBoardReady || { echo "⛔ ERROR: the board could not be made ready to be written -- refusing to report a result" >&2 ; exit 1 ; }
mv "$rigData/board/running/$rigItemA.md" "$rigData/board/review/$rigItemA.md"
: > "$rigTmp/hold"
rigRun2="$( rigReturn "$rigItemA" trk-rig-a "rig-run-1" )"
rigAssert "the return restarted the member"                "$( < "$rigTmp/return.out.rc" ):$( LC_ALL=C grep -c "^RETURN: restarted keeper-myx on $rigItemA" "$rigTmp/return.out" )" 0:1
[ -n "$rigRun2" ] || { cat "$rigTmp/return.out" >&2 ; { echo "⛔ ERROR: the return started no new run -- refusing to report a result" >&2 ; exit 1 ; } ; }
rigWaitFor 20 test -s "$rigTmp/console-in.$rigRun2"
rigAssert "the new run has a new id, in the same coworking session, on the same item" \
	"$( [ "$rigRun2" != rig-run-1 ] && printf new ):$( grep -c -x 'session-id: rig-cow' "$rigSpawned/trk-rig-a/$rigRun2.spawn.md" ):$( LC_ALL=C grep -c -x "spawned-by: $rigItemA" "$rigSpawned/trk-rig-a/$rigRun2.spawn.md" )" new:1:1
rigAssert "control: it is running, and its own store holds no grant" \
	"$( grep -c -x 'status: spawn-started' "$rigSpawned/trk-rig-a/$rigRun2.spawn.md" ):$( rigLoc "$rigItemA" ):$( [ -s "$rigSessions/$rigRun2/grants" ] && printf has || printf none )" 1:running:none
rigAssert "the grant read admits the restarted run's call" "$( rigGrantRead keeper-myx "$rigRun2" "$rigFileA" )" session
rigAssert "and names the grant it was given"               "$( LC_ALL=C grep -c -x "GRANT: session $rigIdA" "$rigTmp/read.out" )" 1
rigAssert "the restarted run's served Write goes through"  "$( rigWrite keeper-myx "$rigRun2" "$rigFileA" second-run )" written
rigRun "$rigTmp/holds.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-holds keeper-myx Write "$rigFileA" --session-id "$rigRun2"
rigAssert "the member holds it in the restarted run"       "$( LC_ALL=C grep -m 1 -E '^(HOLDS|NOT-HOLDS)' "$rigTmp/holds.out" )" "HOLDS granted session $rigIdA"
rigRun "$rigTmp/list.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-list keeper-myx --session-id "$rigRun2"
## The restarted run takes its session's own name, so the session is that run and ends with its item.
rigAssert "its list shows the grant, and when it ends"     "$( awk -F'\t' -v itemStem="$rigItemA" '$1 == "session" && $2 == "Write" && $6 == "while item " itemStem " is open" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/list.out" )" 1
## The list over every session reads the sessions registry, built from the records as they stand.
rigRun "$rigTmp/indices.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --make-harness-indices spawned-sessions
rigRun "$rigTmp/list-all.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-list keeper-myx
rigAssert "and so does its list over every session"        "$( awk -F'\t' -v itemStem="$rigItemA" '$1 == "session" && $2 == "Write" && $6 == "while item " itemStem " is open" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/list-all.out" )" 1
rigAssert "the run that ended holds nothing any more"      "$( rigGrantRead keeper-myx rig-run-1 "$rigFileA" )" ""

echo "-- it never extends to another member, another item or another session --"
rigItemB="dispatch-20261011T1200Z-grant-b"
rigOwnerBoardWrite running "$rigItemB.md" -- '---\ntype: dispatch\nowner: keeper-myx\nstatus: dispatch-started\nspawn-id: %s\n---\n\n# rig dispatch\n' rig-run-b
rigRecord rig-run-other spawn-started rig-cow magic-tester "spawned-by: $rigItemA" trk-rig-other
rigRecord rig-run-b spawn-started rig-cow keeper-myx "spawned-by: $rigItemB" trk-rig-b
rigRecord rig-run-c spawn-started rig-cow-2 keeper-myx "spawned-by: $rigItemA" trk-rig-c
rigRecord rig-run-d spawn-started rig-cow keeper-myx "" trk-rig-d
rigAssert "another member's run on the same item is not let through" "$( rigGrantRead magic-tester rig-run-other "$rigFileA" )" ""
rigAssert "nor is its served Write"                        "$( rigWrite magic-tester rig-run-other "$rigFileA" other-member | sed 's/ .*//' ):$( < "$rigFileA" )" refused:second-run
rigAssert "nor the member itself under another member's run" "$( rigGrantRead keeper-myx rig-run-other "$rigFileA" )" ""
rigAssert "the same member's run on another item is not let through" "$( rigGrantRead keeper-myx rig-run-b "$rigFileA" )" ""
rigAssert "nor is its served Write"                        "$( rigWrite keeper-myx rig-run-b "$rigFileA" other-item | sed 's/ .*//' ):$( < "$rigFileA" )" refused:second-run
rigAssert "the same member's run on that item in another session is not let through" "$( rigGrantRead keeper-myx rig-run-c "$rigFileA" )" ""
rigAssert "nor a run of that member in the session that works no item" "$( rigGrantRead keeper-myx rig-run-d "$rigFileA" )" ""
rigAssert "control: the restarted run is still let through" "$( rigGrantRead keeper-myx "$rigRun2" "$rigFileA" )" session

echo "-- an allow answered after the restart reaches the new run; an allow-once stays the old run's --"
rigAssert "the earlier run's other refused call is not granted yet" "$( rigGrantRead keeper-myx "$rigRun2" "$rigWs/ELSE/late.txt" )" ""
rigAssert "it is allowed for the session after the restart" "$( rigGrantOpen human-owner rig-run-1 "$rigIdLate" session )" session
rigAssert "and the restarted run's served Write goes through" "$( rigWrite keeper-myx "$rigRun2" "$rigWs/ELSE/late.txt" late-run )" written
rigAssert "an allow-once is opened on the earlier run's third call" "$( rigGrantOpen human-owner rig-run-1 "$rigIdOnce" once )" once
rigAssert "and is not the restarted run's"                 "$( rigGrantRead keeper-myx "$rigRun2" "$rigWs/ELSE/once.txt" )" ""

echo "-- every restart: the run restarted a second time is let through too --"
rm -f "$rigTmp/hold"
rigWaitFor 40 test -f "$rigData/board/review/$rigItemA.md"
rigAssert "the second run ended, its item back in review"  "$( rigLoc "$rigItemA" )" review
rigAssert "the grant holds while the item waits in review" "$( rigGrantRead keeper-myx "$rigRun2" "$rigFileA" )" session
: > "$rigTmp/hold"
## A restart takes its session's own name (the record is <session-id>.spawn.md), so the run restarted a second time is told by the spawn-id its record carries now.
rigSpawnIdSecond="$( LC_ALL=C sed -n 's/^spawn-id: //p' "$rigSpawned/trk-rig-a/$rigRun2.spawn.md" )"
rigReturn "$rigItemA" trk-rig-a "rig-run-1 $rigRun2" > /dev/null
rigRun3="$rigRun2"
[ "$( LC_ALL=C grep -c "^RETURN: restarted keeper-myx on $rigItemA" "$rigTmp/return.out" )" = 1 ] || { cat "$rigTmp/return.out" >&2 ; { echo "⛔ ERROR: the second return started no new run -- refusing to report a result" >&2 ; exit 1 ; } ; }
rigWaitFor 20 test -s "$rigTmp/console-in.$rigRun3"
rigAssert "a third run, a new spawn-id on from the second"  "$( [ "$( LC_ALL=C sed -n 's/^spawn-id: //p' "$rigSpawned/trk-rig-a/$rigRun3.spawn.md" )" != "$rigSpawnIdSecond" ] && printf new ):$( grep -c -x 'session-id: rig-cow' "$rigSpawned/trk-rig-a/$rigRun3.spawn.md" )" new:1
rigAssert "its call goes through"                          "$( rigGrantRead keeper-myx "$rigRun3" "$rigFileA" ):$( rigWrite keeper-myx "$rigRun3" "$rigFileA" third-run )" session:written

echo "-- it ends when the coworking session ends, when the item is closed, and when it is revoked --"
mkdir -p "$rigSessions/rig-cow" && : > "$rigSessions/rig-cow/ended"
## A restart is the same session under a new spawn record, so the session is that run: a marker beside its live record ends nothing (the record decides), and the session lasts while its item is open.
rigAssert "an end marker beside the live record of the restarted run ends nothing: still let through" "$( rigGrantRead keeper-myx "$rigRun3" "$rigFileA" )" session
rigAssert "and the served Write goes through"              "$( rigWrite keeper-myx "$rigRun3" "$rigFileA" after-session | sed 's/ .*//' ):$( < "$rigFileA" )" written:after-session
rm -f "$rigSessions/rig-cow/ended"
rigAssert "control: the session running again, let through" "$( rigGrantRead keeper-myx "$rigRun3" "$rigFileA" )" session
rigOwnerBoardReady || { echo "⛔ ERROR: the board could not be made ready to be written -- refusing to report a result" >&2 ; exit 1 ; }
mv "$rigData/board/running/$rigItemA.md" "$rigData/board/processed/$rigItemA.md"
rigAssert "the item closed: not let through"               "$( rigGrantRead keeper-myx "$rigRun3" "$rigFileA" )" ""
rigAssert "nor is the served Write"                        "$( rigWrite keeper-myx "$rigRun3" "$rigFileA" after-close | sed 's/ .*//' ):$( < "$rigFileA" )" refused:after-session
rigRun "$rigTmp/list-closed.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-list keeper-myx --session-id "$rigRun3"
rigAssert "and its list no longer shows it"                "$( awk -F'\t' '$1 == "session" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/list-closed.out" )" 0
rigOwnerBoardReady || { echo "⛔ ERROR: the board could not be made ready to be written -- refusing to report a result" >&2 ; exit 1 ; }
mv "$rigData/board/processed/$rigItemA.md" "$rigData/board/running/$rigItemA.md"
rigAssert "control: the item open again, let through"      "$( rigGrantRead keeper-myx "$rigRun3" "$rigFileA" )" session
rigRun "$rigTmp/revoke.out" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-permission-revoke "$rigIdA" --session-id "$rigRun3"
rigAssert "revoked by its id, named by the restarted run"  "$( < "$rigTmp/revoke.out.rc" ):$( LC_ALL=C grep -c -x "REVOKED: $rigIdA" "$rigTmp/revoke.out" )" 0:1
rigAssert "revoked: not let through"                       "$( rigGrantRead keeper-myx "$rigRun3" "$rigFileA" )" ""
rigAssert "nor is the served Write"                        "$( rigWrite keeper-myx "$rigRun3" "$rigFileA" after-revoke | sed 's/ .*//' ):$( < "$rigFileA" )" refused:after-session
rigAssert "the other grant of that run still stands"       "$( rigGrantRead keeper-myx "$rigRun3" "$rigWs/ELSE/late.txt" )" session
rm -f "$rigTmp/hold"
rigWaitFor 40 test -f "$rigData/board/review/$rigItemA.md"

echo "-- a run that started its own session: the restart joins that session, and is let through --"
rigItemL="dispatch-20261011T1200Z-grant-l"
rigFileL="$rigWs/ELSE/l.txt"
rigRecord rig-lone-1 spawn-started rig-lone-1 keeper-myx "spawns: $rigItemL" trk-rig-l
rigOwnerBoardWrite running "$rigItemL.md" -- '---\ntype: dispatch\nowner: keeper-myx\nstatus: dispatch-started\nspawn-id: %s\n---\n\n# rig dispatch\n' rig-lone-1
rigIdL="$( rigRefusalOf keeper-myx rig-lone-1 "$rigFileL" )"
[ -n "$rigIdL" ] || { echo "⛔ ERROR: the harness gate recorded no refusal for the lone run's Write -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "allowed for the session"                        "$( rigGrantOpen human-owner rig-lone-1 "$rigIdL" session ):$( rigGrantRead keeper-myx rig-lone-1 "$rigFileL" )" session:session
LC_ALL=C sed -i.bak "s/^status: .*\$/status: spawn-succeeded/" "$rigSpawned/trk-rig-l/rig-lone-1.spawn.md" && rm -f "$rigSpawned/trk-rig-l/rig-lone-1.spawn.md.bak"
rigOwnerBoardReady || { echo "⛔ ERROR: the board could not be made ready to be written -- refusing to report a result" >&2 ; exit 1 ; }
mv "$rigData/board/running/$rigItemL.md" "$rigData/board/review/$rigItemL.md"
: > "$rigTmp/hold"
rigReturn "$rigItemL" trk-rig-l "rig-lone-1" > /dev/null
rigLone2=rig-lone-1
[ "$( LC_ALL=C grep -c "^RETURN: restarted keeper-myx on $rigItemL" "$rigTmp/return.out" )" = 1 ] || { cat "$rigTmp/return.out" >&2 ; { echo "⛔ ERROR: the return of the lone run started no new run -- refusing to report a result" >&2 ; exit 1 ; } ; }
rigWaitFor 20 test -s "$rigTmp/console-in.$rigLone2"
rigAssert "the new run joined the session its first run started" "$( grep -c -x 'session-id: rig-lone-1' "$rigSpawned/trk-rig-l/$rigLone2.spawn.md" )" 1
rigAssert "its call goes through"                          "$( rigGrantRead keeper-myx "$rigLone2" "$rigFileL" ):$( rigWrite keeper-myx "$rigLone2" "$rigFileL" lone-second )" session:written
rigOwnerBoardReady || { echo "⛔ ERROR: the board could not be made ready to be written -- refusing to report a result" >&2 ; exit 1 ; }
mv "$rigData/board/running/$rigItemL.md" "$rigData/board/processed/$rigItemL.md"
rigAssert "until the item is closed"                       "$( rigGrantRead keeper-myx "$rigLone2" "$rigFileL" )" ""
rigOwnerBoardReady || { echo "⛔ ERROR: the board could not be made ready to be written -- refusing to report a result" >&2 ; exit 1 ; }
mv "$rigData/board/processed/$rigItemL.md" "$rigData/board/running/$rigItemL.md"
rm -f "$rigTmp/hold"
rigWaitFor 40 test -f "$rigData/board/review/$rigItemL.md"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SESSION GRANT RESTART CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_GRANT_RESTART: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
