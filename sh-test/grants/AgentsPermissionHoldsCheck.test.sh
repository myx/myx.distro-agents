#!/usr/bin/env bash
## Behavioural check on the team permission model (AgentsTools.PermissionHolds.include):
## the layers a member holds, no approving what you don't hold, routing up the chain,
## passing a permission on within its limits, a task's permission set, task expiry,
## per-member harness write roots, an allow-read row that reads but never writes, and the event-track
## posts of a pass, of a set applied and of a set denied. Offline: a Slack-shaped fake curl is first on PATH,
## a ps that lists the rig's own runs only is beside it, and everything runs in a workspace under this
## check's temp tree.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
## The runner gives every test a team rig as the default workspace mode (AgentsRunTests.sh); a run by hand takes the same default, so the result is the same either way.
: "${MDAT_WORKSPACE_MODE:=team-rig}" ; export MDAT_WORKSPACE_MODE
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigTools="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin this workspace resolves: $rigHarness"
for rigNeed in magic-tester magic-developer magic-coordinator ; do
	[ -r "${MDAT_SKILLSET_ROOT:-}/$rigNeed/$rigNeed.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigNeed"
done

. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPermissionHoldsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
## The check is bounded: an operation that never returns fails here, said on stderr, instead of
## holding the batch that runs it. Measured 2026-10-31: one permission-holds call takes 7s, and
## the whole check ran past twenty minutes without a bound of its own.
## The watch ticks once a second and ends by itself once the check is gone: a plain sleep for the
## whole bound outlived the check, held the pipe of whatever ran it until the bound ran out, and
## would signal a pid the check no longer owned.
rigDeadline="${RIG_DEADLINE_SECONDS:-1800}"
## Its tick is waited for apart, so the kill at the end takes the tick with it: a tick left behind is a process the runner fails the check for.
( trap 'kill "${rigTick:-}" 2> /dev/null || : ; exit 0' TERM ; rigLeft="$rigDeadline" ; while [ "$rigLeft" -gt 0 ] ; do kill -0 $$ 2> /dev/null || exit 0 ; sleep 1 & rigTick=$! ; wait "$rigTick" ; rigLeft=$(( rigLeft - 1 )) ; done
  printf '%s: no result within %ss, so an operation never returned\n' "PERMISSION_HOLDS" "$rigDeadline" >&2 ; kill -TERM $$ 2> /dev/null || : ; sleep 5 ; kill -KILL $$ 2> /dev/null || : ) &
rigWatchdog=$!
trap 'kill "${rigWatchdog:-}" 2> /dev/null || : ; wait "${rigWatchdog:-}" 2> /dev/null || : ; chmod -R u+w "$rigTmp" 2>/dev/null || : ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/home"
cp "$rigTest/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
## THE RIG'S OWN PROCESS LIST. A spawn is found running by its spawn id in the host's process
## list (AgentsToolsRunningSpawns). A rig that read the real list would take any process
## of this host whose command line holds one of its ids -- another run of this check, a session
## whose brief quotes one -- for a live run of its own. So the ps first on PATH answers the
## whole-host listing from the rig's own list, one `<pid> <command line>` line a run, and hands
## every other call to the real ps.
RIG_PS_REAL="$( command -v ps )" || rigRefuse "no ps on PATH to hand the other calls to"
RIG_PS_LIST="$rigTmp/ps.list"
export RIG_PS_REAL RIG_PS_LIST
: > "$RIG_PS_LIST"
cat > "$rigTmp/bin/ps" <<'RIGPS'
#!/bin/sh
case " $* " in
	*" -A "*)
		case "$*" in
			*pid=*) cat "$RIG_PS_LIST" 2> /dev/null ;;
			*) sed 's/^[^ ]* //' "$RIG_PS_LIST" 2> /dev/null ;;
		esac
		exit 0
	;;
esac
exec "$RIG_PS_REAL" "$@"
RIGPS
chmod +x "$rigTmp/bin/ps"
PATH="$rigTmp/bin:$PATH"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH"
[ "$( command -v ps )" = "$rigTmp/bin/ps" ] || rigRefuse "the rig's own ps is not first on PATH, so this check would read the host's process list"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHas(){ ## file, text
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	case "$( cat "$1" )" in *"$2"*) printf yes ;; *) printf no ;; esac
}

## The rig workspace: a coworking session rig-cow with the coordinator, the developer
## (spawned by the coordinator) and the tester; a task item; standing rows.
rigWs="$rigTmp/ws"
rigData="$rigWs/DATA"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned/rig-cow" \
	"$rigWs/DEV" "$rigWs/ELSE" "$rigWs/KEEP"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' > "$rigWs/.local/.agents/magic-team.agent.env"
{
	printf 'magic-developer:ws:workspace:Edit(/%s/DEV/**)\n' "$rigWs"
	printf 'keeper-myx:ws:namespace:Edit(/%s/KEEP/**)\n' "$rigWs"
	printf 'keeper-myx:ws:tool:WebFetch:https://docs.rig.example/*\n'
	## magic-architect's rows as its magic-team: floor directives in myx.distro-agents/project.inf write them
	printf 'magic-architect:ws:tool:WebFetch\n'
	printf 'magic-architect:ws:tool:WebSearch\n'
} > "$rigWs/.local/agents/permissions.registry"
## The rig workspace's floor rows (its own .local/temp, the member directories it can read, the
## source docs where it would have agents) live in its grants index and its per-member slice,
## written by the index builder the code uses (AgentsToolsGrantsIndexWrite), never by hand:
## the harness's per-member file gate reads the slice, so a rig that skips this build reads no
## floor at all. An empty members registry makes it a tooling workspace with no agents, which
## the builder still gives the temp floor and the machine member directories. Built after the
## registry above, so the keeper rows are unrolled with the floor; a later registry append is
## picked up by the index-ensure the readers run on a stale index.
: > "$rigWs/.local/agents/members.registry"
( cd "$rigWs" && env HOME="$rigTmp/home" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_WORKSPACE_MODE=team-rig \
	bash "$rigTools" --make-agents-indices grants 2> "$rigTmp/index-build.err" ) || rigRefuse "the rig's grants index could not be built: $( LC_ALL=C grep -m1 -e ERROR -e 'could not write' "$rigTmp/index-build.err" 2>/dev/null )"
## Running sessions: a session grant ends when its session closes (AgentsToolsGrantsSessionEnded).
## Each record names this host, so its run can be measured here.
rigHost="$( hostname -s 2>/dev/null || echo unknown )"
rigSpawnRecord(){ ## spawn id, owner, parent session id
	printf -- '---\nsession-id: rig-cow\nspawn-id: %s\n%shost: %s\nowner: %s\nstatus: spawn-started\n---\n\n# Spawn session\n' \
		"$1" "${3:+parent-spawn-id: $3$'\n'}" "$rigHost" "$2" > "$rigWs/.local/agents/spawned/rig-cow/$1.spawn.md"
}
## A LIVE RUN of one spawn: a line of the rig's own process list that carries its spawn id, which
## is how the spawned-sessions render finds a spawn running. Ended by rigDead.
## The tooling keeps the process list it read for 10 s (AgentsToolsRunProcessArgs, .local/temp/ps-args.txt),
## so a change to the rig's list takes that kept copy away: a measure within those seconds would read the old one.
rigLive(){ ## spawn id
	printf '%s rig-run --session-id %s\n' "$(( 900000 + RANDOM ))" "$1" >> "$RIG_PS_LIST"
	rm -f "$rigWs/.local/temp/ps-args.txt"
}
rigDead(){ ## spawn id
	: "${RIG_PS_LIST:?rigDead: RIG_PS_LIST is not set -- nothing was written}"
	LC_ALL=C awk -v gone="$1" '$NF != gone' "$RIG_PS_LIST" > "$RIG_PS_LIST.next" && mv -f "$RIG_PS_LIST.next" "$RIG_PS_LIST"
	rm -f "$rigWs/.local/temp/ps-args.txt"
}
rigSpawnRecord rig-coord magic-coordinator ""
rigSpawnRecord rig-dev magic-developer rig-coord
rigSpawnRecord rig-tester magic-tester rig-coord
## The developer runs now, and the session rig-cow has a thread: a holder taking part is told there.
rigLive rig-dev
mkdir -p "$rigWs/.local/agents/sessions/rig-cow"
printf 'CRIG00001:1700000000.000900\n' > "$rigWs/.local/agents/sessions/rig-cow/session.thread"
rigOwnerBoardWrite running "task-rig.md" -- '---\nstatus: task\nowner: magic-tester\nparticipants: magic-frontender\n---\n\n# Task\n'
RIG_CURL_LOG="$rigTmp/curl.log"
export RIG_CURL_LOG
: > "$RIG_CURL_LOG"

## One team operation as RIG_OP_AGENT in session RIG_OP_SESSION; out and err kept.
RIG_OP_AGENT=""
RIG_OP_SESSION=""
rigOp(){
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID \
		${RIG_OP_SESSION:+MDAT_SPAWN_SESSION_ID="$RIG_OP_SESSION"} ${RIG_OP_AGENT:+MDAT_SPAWN_AGENT="$RIG_OP_AGENT"} \
		HOME="$rigTmp/home" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" RIG_SCENARIO="$rigTmp" bash "$rigTools" "$@" ) > "$rigTmp/op.out" 2> "$rigTmp/op.err"
}
## An in-context helper (no operation of its own) as a script for --intern-mcp-execute, which
## runs it inside the tool's own set-up context: its include, then the call with these arguments.
rigHelperScript(){ ## include, function, arguments...
	printf '. "$MDLT_ORIGIN"/myx/myx.distro-*/sh-lib/*/%s\n' "$1"
	printf '%s' "$2" ; shift 2
	[ $# -eq 0 ] || printf ' %q' "$@"
	printf '\n'
}
rigHolds(){ ## member, tool, target, [session]
	rigOp --intern-op-permission-holds "$1" "$2" "$3" ${4:+--session-id "$4"}
	head -1 "$rigTmp/op.out"
}
rigRefusal(){ ## member, session, tool, target
	rigOp --intern-op-permission-refusal-log "$1" --session-id "$2" --tool "$3" --target "$4" --reason rig
	LC_ALL=C sed -n 's/^\(refusal-[0-9a-f-]*\)$/\1/p' "$rigTmp/op.out" | sed -n 1p
}
rigGrantRead(){ ## member, session, tool, target
	rigOp --intern-op-permission-grant-read "$1" --session-id "$2" --tool "$3" --target "$4"
	LC_ALL=C sed -n 's/^GRANT: \([a-z]*\) .*$/\1/p' "$rigTmp/op.out" | sed -n 1p
}
rigGrantOpen(){ ## approver, session, refusal id, kind, [task], [member whose holding bounds the grant]; prints "<rc> <first GRANT/NOT-HOLDS line>"
	local openRc=0
	rigOp --intern-op-permission-grant-open "$1" --session-id "$2" --refusal-id "$3" --kind "$4" ${5:+--task "$5"} ${6:+--holds-as "$6"} || openRc=$?
	printf '%s %s' "$openRc" "$( LC_ALL=C grep -m1 -E '^(GRANT|NOT-HOLDS):' "$rigTmp/op.out" | LC_ALL=C awk '{ print $1 ; }' )"
}
## A record that closed moved to pending/closed/ (retention); its claim directory stays in pending/. A path under pending/ reads where the record is.
rigAt(){ ## record path under pending/
	if [ -f "$1" ] ; then printf '%s' "$1" ; else printf '%s' "${1%/*}/closed/${1##*/}" ; fi
}
rigField(){ ## file, field
	set -- "$( rigAt "$1" )" "$2"
	LC_ALL=C awk -F': ' -v wantField="$2" '$1 == wantField { print substr( $0, length( wantField ) + 3 ) ; exit ; }' "$1" 2>/dev/null
}
rigSaid(){ ## fixed text... -> how many posts hold every one of them
	local saidFile saidText saidCount=0 saidAll
	rigTrackSettle
	for saidFile in "$rigTmp"/post.[0-9]* ; do
		[ -f "$saidFile" ] || continue
		saidAll=1
		for saidText in "$@" ; do LC_ALL=C grep -q -F -- "$saidText" "$saidFile" || { saidAll="" ; break ; } ; done
		[ -z "$saidAll" ] || saidCount=$(( saidCount + 1 ))
	done
	printf '%s' "$saidCount"
}
## THE OUTBOX DRAINS APART (AgentsTools.InternOpEventTrackPost.include): "A caller never waits for a post
## into a thread: it is queued, a drain is started apart, and the call returns." So once event-track is
## configured, every count of the posts first waits until the outbox holds no post: what the operations
## before it queued has then gone, and nothing lands after a count is taken.
rigTrackOn=""
rigTrackSettle(){
	[ -n "$rigTrackOn" ] || return 0
	local settleLeft=600
	while [ "$settleLeft" -gt 0 ] ; do
		set -- "$rigWs"/.local/agents/event-track-send/*/[0-9]*
		[ -e "$1" ] || return 0
		settleLeft=$(( settleLeft - 1 ))
		command sleep 0.2
	done
	printf '  NOTE  the event-track outbox still holds a post after 120 s: %s\n' "$1" >&2
}
rigCalls(){ ## method
	rigTrackSettle
	LC_ALL=C awk -v wantMethod="$1" '$0 == wantMethod { hitCount++ ; } END { print hitCount + 0 ; }' "$RIG_CURL_LOG"
}
## A permission escalation record for one refusal, addressed to the coordinator, as AskUserQuestion leaves it.
rigPermissionAsk(){ ## owner, session, refusal id
	printf '# Permission\n\nMay I?\n' | ( cd "$rigWs" && env -u MDAT_SPAWN_AGENT MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" RIG_SCENARIO="$rigTmp" bash "$rigTools" \
		--intern-op-pending-reply-open "$1" --to CRIG00001 --session-id "$2" --kind permission --address-to magic-coordinator \
		--refusal-id "$3" --channel CRIG00001 --question-ts 1700000000.000001 --thread-ts 1700000000.000001 --addressees URIGOWNER --asking-accounts ' URIGSELF1 ' 2>/dev/null )
}

echo "-- (a) the floor and (b) per-member defaults, files and tools --"
rigAssert "a team tool is the floor"                       "$( rigHolds magic-tester SendMessage '' )" "HOLDS floor"
rigAssert "the team scratch is the floor"                  "$( rigHolds magic-tester Write "$rigWs/.local/temp/team/x" )" "HOLDS floor"
rigAssert "its own temp is the floor"                      "$( rigHolds magic-tester Edit "$rigWs/.local/temp/member/magic-tester/x" )" "HOLDS floor"
rigAssert "so is all of .local/temp, another member's temp included" "$( rigHolds magic-tester Edit "$rigWs/.local/temp/member/magic-developer/x" )" "HOLDS floor"
rigAssert "the workspace source is in no member's floor"   "$( rigHolds magic-tester Read "$rigWs/source/a.txt" )" "NOT-HOLDS"
rigAssert "a member folder is read by the floor"           "$( rigHolds magic-tester Read "$( cd "$MDAT_SKILLSET_ROOT/magic-developer" && pwd -P )/magic-developer.basic.md" )" "HOLDS floor"
rigAssert "a keeper's own domain is standing rwe"          "$( rigHolds keeper-myx Edit "$rigWs/KEEP/a/b.txt" ):$( rigHolds keeper-myx Execute "$rigWs/KEEP/run.sh" ):$( rigHolds keeper-myx Read "$rigWs/KEEP/.env" )" "HOLDS standing:HOLDS standing:HOLDS standing"
rigAssert "nobody else's domain is held by it"             "$( rigHolds keeper-myx Write "$rigWs/DEV/x" )" "NOT-HOLDS"
rigAssert "a .. out of a domain is never covered"          "$( rigHolds keeper-myx Write "$rigWs/KEEP/../ELSE/x" )" "NOT-HOLDS"
## WebFetch is a floor tool: the origin's project.inf declares the wildcard row
## `magic-team:permissions:workspace:*:allow-tool:*:WebFetch`, so every member holds it for every
## target, and the floor answers ahead of any standing WebFetch row. What a standing row alone gives
## is measured on WebSearch, which no floor row grants (the bare row below).
rigAssert "a floor tool is held at its every target"       "$( rigHolds keeper-myx WebFetch https://docs.rig.example/a/b )" "HOLDS floor"
rigAssert "and past a standing row's own prefix"           "$( HOME="$rigTmp" rigHolds keeper-myx WebFetch https://other.rig.example/ )" "HOLDS floor"
rigAssert "a bare tool row holds any target"               "$( rigHolds magic-architect WebSearch 'any query' )" "HOLDS standing"
rigAssert "another member holds it, and nothing wider"     "$( rigHolds magic-developer WebFetch https://docs.rig.example/a ):$( rigHolds magic-developer WebSearch 'any query' )" "HOLDS floor:NOT-HOLDS"
rigAssert "cred starts with no member"                     "$( rigHolds magic-architect cred prod-db ):$( rigHolds magic-coordinator spend 100usd )" "NOT-HOLDS:NOT-HOLDS"
rigAssert "the human-owner holds everything"               "$( rigHolds human-owner cred prod-db ):$( rigHolds URIGOWNER Write /anywhere )" "HOLDS human-owner:HOLDS human-owner"
rigHelperScript AgentsTools.InternOpPermission.include AgentsToolsPermissionHoldersPrint Write "$rigWs/DEV/a" --session-id rig-tester | rigOp --intern-mcp-execute
rigAssert "holders: participants that hold it, then the human-owner" "$( LC_ALL=C tr '\n' '|' < "$rigTmp/op.out" )" "HOLDER: magic-developer standing|HOLDER: human-owner human-owner|"

echo "-- rule 1: the coordinator approving what it does not hold --"
rigIdDev="$( rigRefusal magic-tester rig-tester Write "$rigWs/DEV/a.txt" )"
[ -n "$rigIdDev" ] || rigRefuse "no refusal could be recorded"
rigAssert "grant-open by a non-holder is refused, rc 3"   "$( rigGrantOpen magic-coordinator rig-tester "$rigIdDev" session )" "3 NOT-HOLDS:"
rigAssert "naming the holder up the chain"                 "$( rigHas "$rigTmp/op.out" 'HOLDERS: magic-developer human-owner' )" yes
rigAssert "and nothing is granted"                         "$( rigGrantRead magic-tester rig-tester Write "$rigWs/DEV/a.txt" )" ""
rigAssert "a holder's approval is granted"                 "$( rigGrantOpen magic-developer rig-tester "$rigIdDev" session )" "0 GRANT:"
rigAssert "and admits the call"                            "$( rigGrantRead magic-tester rig-tester Write "$rigWs/DEV/a.txt" )" session
rigIdHuman="$( rigRefusal magic-tester rig-tester Write "$rigWs/ELSE/h.txt" )"
rigAssert "the human-owner's account approves anything"    "$( rigGrantOpen URIGOWNER rig-tester "$rigIdHuman" once )" "0 GRANT:"
rigIdHuman2="$( rigRefusal magic-tester rig-tester Write "$rigWs/ELSE/h2.txt" )"
rigAssert "and so does human-owner by name"                "$( rigGrantOpen human-owner rig-tester "$rigIdHuman2" once )" "0 GRANT:"
## A person at a console grants as user-<account> (F6.10) and is held to what another member holds, here named: the grant is no wider than that member's, and
## recorded under the person.
rigIdPerson="$( rigRefusal magic-tester rig-tester Write "$rigWs/DEV/p.txt" )"
rigAssert "a person is held to the holding named for it: where that member does not hold the call, refused rc 3, naming the member that was asked" \
	"$( rigGrantOpen user-rig rig-tester "$rigIdPerson" session '' magic-coordinator ) $( rigHas "$rigTmp/op.out" 'NOT-HOLDS: magic-coordinator Write' )" "3 NOT-HOLDS: yes"
rigAssert "a person who holds nothing itself is refused with no holding named" "$( rigGrantOpen user-rig rig-tester "$rigIdPerson" session )" "3 NOT-HOLDS:"
rigAssert "where the member named holds it, the grant is written, to the one who asked" "$( rigGrantOpen user-rig rig-tester "$rigIdPerson" session '' magic-developer )" "0 GRANT:"
rigAssert "and recorded under the person who gave it, never under the member whose holding bounded it" \
	"$( LC_ALL=C grep -c -F -e ":user-rig:" "$rigWs/.local/agents/sessions/rig-tester/grants" ):$( LC_ALL=C grep -F -e "$rigIdPerson" "$rigWs/.local/agents/sessions/rig-tester/grants" | LC_ALL=C grep -c -F -e ":magic-developer:" )" "1:0"
rigAssert "the call it admits is the asker's own" "$( rigGrantRead magic-tester rig-tester Write "$rigWs/DEV/p.txt" )" session

echo "-- allow for this session is that run's own: no other participant of the coworking session is let through --"
rigIdSession="$( rigRefusal magic-tester rig-tester Write "$rigWs/ELSE/s.txt" )"
rigAssert "a session grant for one participant's refused call"  "$( rigGrantOpen human-owner rig-tester "$rigIdSession" session )" "0 GRANT:"
## A second run of the same member in the same coworking session, for this block only.
rigSpawnRecord rig-tester-2 magic-tester rig-coord
rigAssert "admits that participant's own call"              "$( rigGrantRead magic-tester rig-tester Write "$rigWs/ELSE/s.txt" )" session
rigAssert "and not the same call of another participant"    "$( rigGrantRead magic-developer rig-dev Write "$rigWs/ELSE/s.txt" )" ""
rigAssert "nor of another run of the same member in that session" "$( rigGrantRead magic-tester rig-tester-2 Write "$rigWs/ELSE/s.txt" )" ""
rigAssert "it is kept in that run's own store, never in the coworking session's" \
	"$( cat "$rigWs/.local/agents/sessions/rig-tester/grants" 2>/dev/null | LC_ALL=C grep -c -F -- "$rigIdSession" ):$( cat "$rigWs/.local/agents/sessions/rig-cow/grants" 2>/dev/null | LC_ALL=C grep -c -F -- "$rigIdSession" )" "1:0"
rm -f "$rigWs/.local/agents/spawned/rig-cow/rig-tester-2.spawn.md"

echo "-- rule 1 on the escalation answer: routed to a holder participant --"
rigIdR="$( rigRefusal magic-tester rig-tester Write "$rigWs/DEV/r.txt" )"
rigPend="$( rigPermissionAsk magic-tester rig-tester "$rigIdR" )"
[ -n "$rigPend" ] || rigRefuse "no escalation record could be opened"
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord rigOp --answer-escalation --team-member magic-coordinator "$rigPend" allow-session
rigAssert "the coordinator's allow is not applied"         "$( rigHas "$rigTmp/op.out" "ESCALATION: $rigPend rerouted" )" yes
rigAssert "it is re-addressed to the holder, who runs in this session" "$( rigField "$rigWs/.local/agents/pending/$rigPend.md" address-to )" magic-developer
rigAssert "the holder is told in the session's thread, by name, with why it is theirs and the request to name, its id at the end and never at the head of the line" \
	"$( rigSaid 'A permission request asked by magic-tester is now yours to answer, magic-developer. magic-coordinator does not hold Write on `' "naming request \`$rigPend\`." '"thread_ts":"1700000000.000900"' ):$( rigSaid "Permission request $rigPend" )" "1:0"
rigAssert "its record says who it waits on now"             "$( rigField "$rigWs/.local/agents/pending/$rigPend.md" blocked-on )" "reply from magic-developer"
rigAssert "and the thread it was answered in is told the answer is not applied, and who it goes to" \
	"$( rigSaid 'Read: `allow-session` by magic-coordinator, and it is not applied: magic-coordinator does not hold Write' 'The question now goes to magic-developer, and stays open.' '"thread_ts":"1700000000.000001"' )" 1
rigAssert "and stays open"                                 "$( rigField "$rigWs/.local/agents/pending/$rigPend.md" status )" reply-pending
rigAssert "nothing was granted"                            "$( rigGrantRead magic-tester rig-tester Write "$rigWs/DEV/r.txt" )" ""
RIG_OP_AGENT=magic-developer RIG_OP_SESSION=rig-dev rigOp --answer-escalation --team-member magic-developer "$rigPend" allow-session
rigAssert "the holder's answer is applied"                 "$( rigHas "$rigTmp/op.out" "GRANT: session $rigIdR" )" yes
rigAssert "and the call is admitted"                       "$( rigGrantRead magic-tester rig-tester Write "$rigWs/DEV/r.txt" )" session

echo "-- no holder among the participants: up to the human-owner through the forward --"
rigPosts="$( rigCalls chat.postMessage )"
rigIdE="$( rigRefusal magic-tester rig-tester Write "$rigWs/ELSE/e.txt" )"
rigPend="$( rigPermissionAsk magic-tester rig-tester "$rigIdE" )"
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord rigOp --answer-escalation --team-member magic-coordinator "$rigPend" allow-once
rigAssert "re-addressed to the human-owner"                "$( rigField "$rigWs/.local/agents/pending/$rigPend.md" address-to )" human-owner
rigAssert "through the existing forward"                   "$( [ -n "$( rigField "$rigWs/.local/agents/pending/$rigPend.md" forward-ts )" ] && printf yes || printf no )" yes
rigAssert "one post was made for it"                       "$(( $( rigCalls chat.postMessage ) - rigPosts >= 1 ))" 1
rigForwardTs="$( rigField "$rigWs/.local/agents/pending/$rigPend.md" forward-ts )"
rigAssert "the request is posted to the human-owner with why it came up, and its three answer emoji are placed under it" \
	"$( LC_ALL=C grep -l -F 'The answer in this thread is the verdict for this request. magic-coordinator does not hold Write on `' "$rigTmp"/post.[0-9]* 2>/dev/null | LC_ALL=C awk 'END { print NR ; }' ):$( LC_ALL=C awk -v want="$rigForwardTs" '$1 == want { printf "%s ", $2 ; }' "$rigTmp/reactions" 2>/dev/null )" "1:x one repeat "
rigAssert "and it shows the human-owner no request id" \
	"$( LC_ALL=C grep -l -F 'The answer in this thread is the verdict' "$rigTmp"/post.[0-9]* 2>/dev/null | LC_ALL=C xargs grep -l -F -- "$rigPend" 2>/dev/null | LC_ALL=C awk 'END { print NR ; }' )" 0
rigAssert "its record says it waits on the human-owner"    "$( rigField "$rigWs/.local/agents/pending/$rigPend.md" blocked-on )" "reply from human-owner"
## A holder that is not running in this session is never chosen: nobody there would see the request.
rigDead rig-dev
rigIdN="$( rigRefusal magic-tester rig-tester Write "$rigWs/DEV/n.txt" )"
rigPend="$( rigPermissionAsk magic-tester rig-tester "$rigIdN" )"
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord rigOp --answer-escalation --team-member magic-coordinator "$rigPend" allow-session
rigAssert "a holder with no live run in the session is passed over: the request goes to the human-owner, posted" \
	"$( rigField "$rigWs/.local/agents/pending/$rigPend.md" address-to ):$( [ -n "$( rigField "$rigWs/.local/agents/pending/$rigPend.md" forward-ts )" ] && printf posted || printf silent )" "human-owner:posted"
## Where it cannot be posted to who it goes up to, it is not re-addressed at all, and that is said.
rigIdQ="$( rigRefusal magic-tester rig-tester Write "$rigWs/DEV/q2.txt" )"
rigPend="$( rigPermissionAsk magic-tester rig-tester "$rigIdQ" )"
: > "$rigTmp/post-refuse"
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord rigOp --answer-escalation --team-member magic-coordinator "$rigPend" allow-session
rm -f "$rigTmp/post-refuse"
rigAssert "a request that cannot be posted to the human-owner is not re-addressed, and the answer says so" \
	"$( rigField "$rigWs/.local/agents/pending/$rigPend.md" address-to ):$( rigField "$rigWs/.local/agents/pending/$rigPend.md" status ):$( rigHas "$rigTmp/op.err" 'could not be posted to the human-owner either, so it is NOT re-addressed' )" "magic-coordinator:reply-pending:yes"
rigLive rig-dev

echo "-- a cred or spend request goes to the human-owner --"
rigIdC="$( rigRefusal magic-tester rig-tester cred prod-db-password )"
rigHelperScript AgentsTools.InternOpPermission.include AgentsToolsPermissionHoldersPrint cred prod-db-password --session-id rig-tester | rigOp --intern-mcp-execute
rigAssert "nobody in the session holds a cred"            "$( LC_ALL=C tr '\n' '|' < "$rigTmp/op.out" )" "HOLDER: human-owner human-owner|"
rigPend="$( rigPermissionAsk magic-tester rig-tester "$rigIdC" )"
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord rigOp --answer-escalation --team-member magic-coordinator "$rigPend" allow-session
rigAssert "the coordinator's allow goes to the human-owner" "$( rigField "$rigWs/.local/agents/pending/$rigPend.md" address-to )" human-owner
rigIdS="$( rigRefusal magic-tester rig-tester spend 50usd )"
rigAssert "a spend is approved by the human-owner only"   "$( rigGrantOpen magic-architect rig-tester "$rigIdS" once ):$( rigGrantOpen URIGOWNER rig-tester "$rigIdS" once )" "3 NOT-HOLDS::0 GRANT:"

echo "-- passing a permission on, within its limits --"
RIG_OP_AGENT=magic-developer RIG_OP_SESSION=rig-dev
rigOp --pass-permission --team-member magic-developer --to magic-tester --tool Write --target "$rigWs/DEV/sub/**" --kind session
rigAssert "a holder passes part of its own to a participant" "$( LC_ALL=C sed -n 's/^GRANT: \([a-z]*\) .*/\1/p' "$rigTmp/op.out" )" session
RIG_OP_AGENT="" RIG_OP_SESSION=""
rigAssert "the receiver is admitted under it"             "$( rigGrantRead magic-tester rig-tester Write "$rigWs/DEV/sub/x/y.txt" )" session
rigAssert "and nowhere else"                               "$( rigGrantRead magic-tester rig-tester Write "$rigWs/DEV/z.txt" )" ""
RIG_OP_AGENT=magic-developer RIG_OP_SESSION=rig-dev
rigOp --pass-permission --team-member magic-developer --to magic-tester --tool Write --target "$rigWs/**" --kind session || :
rigAssert "more than the passer holds is refused"         "$( rigHas "$rigTmp/op.err" 'does not hold' ):$( LC_ALL=C grep -c '^GRANT:' "$rigTmp/op.out" )" "yes:0"
rigOp --pass-permission --team-member magic-developer --to magic-frontender --tool Write --target "$rigWs/DEV/f/**" --kind session || :
rigAssert "a non-participant is refused"                   "$( rigHas "$rigTmp/op.err" 'takes no part' )" yes
rigOp --pass-permission --team-member magic-developer --to magic-tester --tool Write --target "$rigWs/DEV/t/**" --kind task --task task-rig
rigAssert "a task pass is written"                         "$( LC_ALL=C sed -n 's/^GRANT: \([a-z]*\) .*/\1/p' "$rigTmp/op.out" )" task
RIG_OP_AGENT=magic-tester RIG_OP_SESSION=rig-tester
rigOp --pass-permission --team-member magic-tester --to magic-coordinator --tool Write --target "$rigWs/DEV/t/**" --kind session || :
rigAssert "a task grant does not pass on for the session" "$( rigHas "$rigTmp/op.err" 'only for task task-rig' )" yes
rigOp --pass-permission --team-member magic-tester --to magic-coordinator --tool Write --target "$rigWs/DEV/t/**" --kind task --task task-rig
rigAssert "but passes on for the same task"                "$( LC_ALL=C sed -n 's/^GRANT: \([a-z]*\) .*/\1/p' "$rigTmp/op.out" )" task
RIG_OP_AGENT=magic-developer
rigOp --pass-permission --team-member magic-tester --to magic-coordinator --tool Write --target "$rigWs/DEV/t/**" --kind once || :
rigAssert "nobody passes as another member"                "$( rigHas "$rigTmp/op.err" 'cannot act as magic-tester' )" yes
RIG_OP_AGENT="" RIG_OP_SESSION=""

echo "-- a task grant expires when its item closes --"
rigAssert "the task pass admits while the item is open"    "$( rigGrantRead magic-tester rig-tester Write "$rigWs/DEV/t/a.txt" )" task
rigIdT="$( rigRefusal magic-tester rig-tester Write "$rigWs/DEV/task.txt" )"
rigAssert "a task grant from a refusal"                    "$( rigGrantOpen magic-developer rig-tester "$rigIdT" task task-rig )" "0 GRANT:"
rigAssert "admits while the item is open"                  "$( rigGrantRead magic-tester rig-tester Write "$rigWs/DEV/task.txt" )" task
rigOwnerBoardReady || rigRefuse "the board could not be made ready to be written"
mv "$rigData/board/running/task-rig.md" "$rigData/board/processed/task-rig.md"
rigAssert "and neither admits once it is processed"        "$( rigGrantRead magic-tester rig-tester Write "$rigWs/DEV/task.txt" ):$( rigGrantRead magic-tester rig-tester Write "$rigWs/DEV/t/a.txt" )" ":"
rigAssert "nor can one be opened for a closed item"        "$( rigGrantOpen magic-developer rig-tester "$rigIdT" task task-rig )" "1 "
rigOwnerBoardReady || rigRefuse "the board could not be made ready to be written"
mv "$rigData/board/processed/task-rig.md" "$rigData/board/running/task-rig.md"

echo "-- the permission set: held entries, ONE ask for the extras, Decisions and grants --"
rigPosts="$( rigCalls chat.postMessage )"
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord
rigOp --request-permission-set --team-member magic-coordinator task-rig --entry "Write:$rigWs/DEV/**" \
	--entry "WebFetch" --entry "cred:rig-api-token" --scope task --session-id rig-cow \
	--participant magic-developer --participant magic-tester
RIG_OP_AGENT="" RIG_OP_SESSION=""
rigAssert "a held entry is said held, by its holder"      "$( rigHas "$rigTmp/op.out" "HELD: Write:$rigWs/DEV/** by magic-developer standing" )" yes
rigAssert "the extras are said"                            "$( LC_ALL=C grep -c '^EXTRA: ' "$rigTmp/op.out" )" 2
rigSetId="$( LC_ALL=C sed -n 's/^PERMISSION-SET: asked //p' "$rigTmp/op.out" )"
rigAssert "ONE ask is posted for them"                     "$(( $( rigCalls chat.postMessage ) - rigPosts ))" 1
rigAssert "a permission-set escalation to the human-owner" "$( rigField "$rigWs/.local/agents/pending/$rigSetId.md" kind ):$( rigField "$rigWs/.local/agents/pending/$rigSetId.md" address-to )" "permission-set:human-owner"
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord rigOp --answer-escalation --team-member magic-coordinator "$rigSetId" allow-set || :
rigAssert "the asking coordinator cannot approve its own set" "$( rigHas "$rigTmp/op.err" 'cannot answer it' ):$( rigField "$rigWs/.local/agents/pending/$rigSetId.md" status )" "yes:reply-pending"
RIG_OP_SESSION=rig-human rigOp --answer-escalation --team-member human-owner "$rigSetId" allow-set
rigAssert "the human-owner's allow-set is applied"         "$( rigHas "$rigTmp/op.out" "ESCALATION: $rigSetId answered" ):$( rigHas "$rigTmp/op.out" 'GRANT: set ' )" "yes:yes"
rigAssert "the set is recorded on the item's Decisions"    "$( rigHas "$rigData/board/running/task-rig.md" 'permission set approved for the task' )" yes
## The row is one of several, comma-separated with a space after each comma, so the assertion
## names the row itself rather than the key that leads the list.
rigAssert "and as its access-control row, for a later dispatch"        "$( rigHas "$rigData/board/running/task-rig.md" 'participants:allow-tool:WebFetch:-:human-owner:' )" yes
rigAssert "every participant holds the extras now"         "$( rigGrantRead magic-tester rig-tester WebFetch https://api.rig.example/v1 ):$( rigGrantRead magic-developer rig-dev cred rig-api-token )" "task:task"
rigAssert "the held entry was not granted to others"       "$( rigGrantRead magic-tester rig-tester Write "$rigWs/DEV/q.txt" )" ""

echo "-- a spawn gets its defaults and the dispatch's approved extras; a planned allow by a non-holder is ignored --"
printf -- '---\nstatus: dispatch-started\nowner: magic-frontender\nsession-id: rig-new\ntracks: task-rig\naccess-control: participants:allow-write:%s:magic-coordinator:20261009T0000Z,participants:allow-write:%s:magic-developer:20261009T0000Z\n---\n\n# Dispatch\n' \
	"$rigWs/ELSE/p.txt" "$rigWs/DEV/p.txt" | rigOwnerBoardPut running "dispatch-rig-new.md"
rigAssert "the tracked item's approved set reaches the spawn" "$( rigGrantRead magic-frontender rig-new WebFetch https://api.rig.example/v2 )" planned
rigAssert "a planned allow signed by a holder admits"      "$( rigGrantRead magic-frontender rig-new Write "$rigWs/DEV/p.txt" )" planned
rigAssert "one signed by a non-holder is ignored"          "$( rigGrantRead magic-frontender rig-new Write "$rigWs/ELSE/p.txt" )" ""
rigAssert "a standing tool needs no grant at all"          "$( rigGrantRead magic-architect rig-arch WebFetch https://docs.rig.example/x )" standing

echo "-- a routine allows its participants permissions for its run --"
## Two rig routines in a rig skillset: one the human-owner maintains, one he does not.
## Session rig-rcow runs the first (its starter's record names it, a joiner inherits it);
## rig-ncow runs the second.
rigSkillsReal="$MDAT_SKILLSET_ROOT"
rigSkills="$rigTmp/skills"
mkdir -p "$rigSkills/magic-tester" "$rigSkills/magic-developer" "$rigSkills/magic-coordinator" "$rigSkills/human-owner" "$rigWs/.local/agents/spawned/rig-rcow" "$rigWs/.local/agents/spawned/rig-ncow"
## A permission-set ask needs two members beside the participants: the one that asks, and the human-owner it is addressed to.
for rigAskMember in magic-coordinator human-owner ; do
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/$rigAskMember/$rigAskMember.basic.md"
done
printf -- '---\nexecutors: magic-tester\nmaintainers: magic-tester, human-owner\ninvitees: magic-developer\naccess-control: magic-tester:allow-write:ROUT/**, executors:allow-tool:WebFetch:https%%3A//ex.rig.example/*, participants:allow-write:PART/**, magic-developer:allow-tool:cred:rig-token\nrequires-session-kind: standalone\n---\n# rig routine\n' \
	> "$rigSkills/magic-tester/magic-tester.rig-review.routine.md"
printf -- '---\nexecutors: magic-tester\nmaintainers: magic-developer\naccess-control: participants:allow-tool:cred:rig-secret, participants:allow-write:DEV/n/**, participants:allow-write:ELSE/**\nrequires-session-kind: standalone\n---\n# rig routine without the human-owner\n' \
	> "$rigSkills/magic-tester/magic-tester.rig-nohuman.routine.md"
printf -- '---\nsession-id: rig-rcow\nspawn-id: rig-rcow\nowner: magic-tester\nroutine: magic-tester.rig-review.routine.md\nstatus: spawn-started\n---\n' > "$rigWs/.local/agents/spawned/rig-rcow/rig-rcow.spawn.md"
printf -- '---\nsession-id: rig-rcow\nspawn-id: rig-r2\nparent-spawn-id: rig-rcow\nowner: magic-developer\nstatus: spawn-started\n---\n' > "$rigWs/.local/agents/spawned/rig-rcow/rig-r2.spawn.md"
printf -- '---\nsession-id: rig-ncow\nspawn-id: rig-ncow\nowner: magic-tester\nroutine: magic-tester.rig-nohuman.routine.md\nstatus: spawn-started\n---\n' > "$rigWs/.local/agents/spawned/rig-ncow/rig-ncow.spawn.md"
export MDAT_SKILLSET_ROOT="$rigSkills"
rigAssert "a member's routine allow holds in that routine's session" "$( rigHolds magic-tester Edit "$rigWs/ROUT/a.txt" rig-rcow )" "HOLDS routine magic-tester.rig-review.routine"
rigAssert "and not in another session"                     "$( rigHolds magic-tester Edit "$rigWs/ROUT/a.txt" rig-tester ):$( rigHolds magic-tester Edit "$rigWs/ROUT/a.txt" )" "NOT-HOLDS:NOT-HOLDS"
rigAssert "nor for another member"                         "$( rigHolds magic-developer Edit "$rigWs/ROUT/a.txt" rig-r2 )" "NOT-HOLDS"
rigAssert "executors: the routine's executor holds it"     "$( rigHolds magic-tester WebFetch https://ex.rig.example/x rig-rcow )" "HOLDS routine magic-tester.rig-review.routine"
rigAssert "and a participant who is no executor does not"  "$( rigHolds magic-developer WebFetch https://ex.rig.example/x rig-r2 )" "NOT-HOLDS"
rigAssert "participants: every participant, a joiner too" "$( rigHolds magic-tester Write "$rigWs/PART/a" rig-rcow ):$( rigHolds magic-developer Write "$rigWs/PART/a" rig-r2 )" "HOLDS routine magic-tester.rig-review.routine:HOLDS routine magic-tester.rig-review.routine"
rigAssert "but no member outside the session"             "$( rigHolds magic-frontender Write "$rigWs/PART/a" rig-rcow )" "NOT-HOLDS"
rigAssert "cred stands with human-owner as a maintainer"   "$( rigHolds magic-developer cred rig-token rig-r2 )" "HOLDS routine magic-tester.rig-review.routine"
rigAssert "the session's grant-read admits it as standing" "$( rigGrantRead magic-tester rig-rcow Edit "$rigWs/ROUT/b.txt" )" standing
rigAssert "cred without human-owner as maintainer is ignored" "$( rigHolds magic-tester cred rig-secret rig-ncow )" "NOT-HOLDS"
rigAssert "and said on stderr"                             "$( rigHas "$rigTmp/op.err" 'needs human-owner among its maintainers' )" yes
rigAssert "an entry a maintainer holds stands without him" "$( rigHolds magic-tester Write "$rigWs/DEV/n/a" rig-ncow )" "HOLDS routine magic-tester.rig-nohuman.routine"
rigAssert "one no maintainer holds is ignored"             "$( rigHolds magic-tester Write "$rigWs/ELSE/a" rig-ncow ):$( rigHas "$rigTmp/op.err" 'none of its maintainers holds it' )" "NOT-HOLDS:yes"
RIG_OP_AGENT=magic-tester RIG_OP_SESSION=rig-rcow
rigOp --pass-permission --team-member magic-tester --to magic-developer --tool Edit --target "$rigWs/ROUT/sub/**" --kind session
rigAssert "a routine permission passes on to a participant" "$( LC_ALL=C sed -n 's/^GRANT: \([a-z]*\) .*/\1/p' "$rigTmp/op.out" )" session
rigOp --pass-permission --team-member magic-tester --to magic-developer --tool Edit --target "$rigWs/**" --kind session || :
rigAssert "more than the routine allows is refused"        "$( rigHas "$rigTmp/op.err" 'does not hold' ):$( LC_ALL=C grep -c '^GRANT:' "$rigTmp/op.out" )" "yes:0"
rigOp --pass-permission --team-member magic-tester --to magic-developer --tool Edit --target "$rigWs/ROUT/t/**" --kind task --task task-rig || :
rigAssert "and it outlives the session for no task"        "$( rigHas "$rigTmp/op.err" 'only for this session' ):$( LC_ALL=C grep -c '^GRANT:' "$rigTmp/op.out" )" "yes:0"
RIG_OP_AGENT="" RIG_OP_SESSION=""
rigAssert "the receiver holds what was passed, as passed"  "$( rigHolds magic-developer Edit "$rigWs/ROUT/sub/x" rig-r2 | LC_ALL=C awk '{ print $1, $2 ; }' )" "HOLDS passed"

echo "-- the routine's access-control: the six verbs, and all denies together override all allows together --"
mkdir -p "$rigWs/.local/agents/spawned/rig-xcow"
printf -- '---\nexecutors: magic-tester\nmaintainers: human-owner\nrequires-session-kind: standalone\naccess-control: participants:allow-tool:WebSearch, participants:deny-tool:WebSearch, participants:allow-write:RULES/**, participants:deny-write:RULES/no/**, participants:allow-read:RRD/**, participants:deny-read:RRD/secret/**, magic-tester:allow-tool:WebFetch\n---\n# rig routine with rows\n' \
	> "$rigSkills/magic-tester/magic-tester.rig-rules.routine.md"
printf -- '---\nsession-id: rig-xcow\nspawn-id: rig-xcow\nowner: magic-tester\nroutine: magic-tester.rig-rules.routine.md\nstatus: spawn-started\n---\n' > "$rigWs/.local/agents/spawned/rig-xcow/rig-xcow.spawn.md"
mkdir -p "$rigWs/.local/agents/spawned/rig-ycow"
printf -- '---\nexecutors: magic-tester\nmaintainers: human-owner\nrequires-session-kind: standalone\naccess-control: participants:allow-tool:RigSpecialTool, participants:allow-tool:RigControlTool\n---\n# rig routine with a tool both ways\n' > "$rigSkills/magic-tester/magic-tester.rig-ycow.routine.md"
printf -- '---\nsession-id: rig-ycow\nspawn-id: rig-ycow\nowner: magic-tester\nroutine: magic-tester.rig-ycow.routine.md\nstatus: spawn-started\n---\n' > "$rigWs/.local/agents/spawned/rig-ycow/rig-ycow.spawn.md"
rigAssert "allow-tool: the member holds the tool its row names" "$( rigHolds magic-tester WebFetch https://x.rig.example/a rig-xcow )" "HOLDS routine magic-tester.rig-rules.routine"
rigAssert "deny-tool beats an allow-tool of the same tool in the same routine" "$( rigHolds magic-tester WebSearch rig-q rig-xcow )" "NOT-HOLDS"
rigAssert "allow-write: every file tool holds the path it names, the read tools too" "$( rigHolds magic-tester Edit "$rigWs/RULES/a.txt" rig-xcow ):$( rigHolds magic-tester Read "$rigWs/RULES/a.txt" rig-xcow )" "HOLDS routine magic-tester.rig-rules.routine:HOLDS routine magic-tester.rig-rules.routine"
rigAssert "deny-write beats the allow-write that covers the path, for both write tools" "$( rigHolds magic-tester Edit "$rigWs/RULES/no/a.txt" rig-xcow ):$( rigHolds magic-tester Write "$rigWs/RULES/no/b.txt" rig-xcow )" "NOT-HOLDS:NOT-HOLDS"
rigAssert "allow-read: the read tools hold the path, no write tool does" "$( rigHolds magic-tester Read "$rigWs/RRD/a.txt" rig-xcow ):$( rigHolds magic-tester Edit "$rigWs/RRD/a.txt" rig-xcow )" "HOLDS routine magic-tester.rig-rules.routine:NOT-HOLDS"
rigAssert "a deny-write takes the write tools of its path, not the read of it" "$( rigHolds magic-tester Read "$rigWs/RULES/no/a.txt" rig-xcow )" "HOLDS routine magic-tester.rig-rules.routine"
rigAssert "deny-read beats the allow-read that covers the path, and leaves the read of other files" "$( rigHolds magic-tester Read "$rigWs/RRD/secret/a.txt" rig-xcow ):$( rigHolds magic-tester Read "$rigWs/RRD/a.txt" rig-xcow )" "NOT-HOLDS:HOLDS routine magic-tester.rig-rules.routine"
rigAssert "the human-owner is never refused, whatever the denies" "$( rigHolds human-owner WebSearch rig-q rig-xcow )" "HOLDS human-owner"
rigAssert "a participant's row for another member grants this one nothing" "$( rigHolds magic-developer WebFetch https://x.rig.example/a rig-xcow )" "NOT-HOLDS"
export MDAT_SKILLSET_ROOT="$rigSkillsReal"

echo "-- harness write roots are per member --"
rigHarnessWrite(){ ## acting member (empty: none), path
	( cd "$rigWs" && printf '{"path":"%s","content":"x"}' "$2" | env -u MDAT_DATA_ROOT -u MDAT_SESSION_UNATTENDED -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_AGENT \
		MDAT_SPAWN_SESSION_ID=rig-harness RIG_SCENARIO="$rigTmp" MMDAPP="$rigWs" ${1:+MDAT_SPAWN_AGENT="$1"} \
		bash "$rigHarness" --intern-tool Write 2>/dev/null ) | LC_ALL=C awk 'NR == 1 { print $1 ; }'
}
. "$rigHere/client/AgentsTools.ClientAccessRoots.include"
rigAssert "the developer's own row is its write root"      "$( MMDAPP="$rigWs" AgentsToolsClientAccessGrantRoots magic-developer | LC_ALL=C grep -c -x -F "$rigWs/DEV" )" 1
rigAssert "and not the tester's"                           "$( MMDAPP="$rigWs" AgentsToolsClientAccessGrantRoots magic-tester | LC_ALL=C grep -c -x -F "$rigWs/DEV" )" 0
rigAssert "the developer's harness writes its domain"     "$( rigHarnessWrite magic-developer "$rigWs/DEV/h.txt" )" "OK:"
rigAssert "the tester's harness does not"                  "$( rigHarnessWrite magic-tester "$rigWs/DEV/h2.txt" )" "ERROR:"
rigAssert "a served call with no member keeps every row"   "$( rigHarnessWrite "" "$rigWs/DEV/h3.txt" )" "OK:"

echo "-- an allow-read row is read only: its member holds the read tools there, and nobody writes --"
mkdir -p "$rigWs/RONLY"
printf 'rig-ronly-seed\n' > "$rigWs/RONLY/r.txt"
printf 'rig-ronly-seed\n' > "$rigWs/ELSE/r.txt"
printf 'magic-tester:ws:workspace:Read(/%s/RONLY/**)\n' "$rigWs" >> "$rigWs/.local/agents/permissions.registry"
rigHarnessRead(){ ## acting member, path -- read, refused or other
	local readOut
	readOut="$( cd "$rigWs" && printf '{"path":"%s"}' "$2" | env -u MDAT_DATA_ROOT -u MDAT_SESSION_UNATTENDED -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_AGENT \
		MDAT_SPAWN_SESSION_ID=rig-harness RIG_SCENARIO="$rigTmp" MMDAPP="$rigWs" ${1:+MDAT_SPAWN_AGENT="$1"} \
		bash "$rigHarness" --intern-tool Read 2>/dev/null )" || :
	case "$readOut" in
		*rig-ronly-seed*) printf read ;;
		*'not in the allowed access-root set'*) printf refused ;;
		*) printf other ;;
	esac
}
echo "-- the member's own deny rows (project.inf deny-write, deny-read, deny-tool) override every allow of every layer --"
mkdir -p "$rigWs/DNY/locked" "$rigWs/DNY/secret"
printf 'magic-tester:ws:workspace:Edit(/%s/DNY/**)\nmagic-tester:ws:workspace:DenyEdit(/%s/DNY/locked/**)\nmagic-tester:ws:workspace:DenyRead(/%s/DNY/secret/**)\nmagic-tester:ws:deny:deny-tool:RigSpecialTool\n' "$rigWs" "$rigWs" "$rigWs" >> "$rigWs/.local/agents/permissions.registry"
rigAssert "a standing write row holds its files" "$( rigHolds magic-tester Edit "$rigWs/DNY/a.txt" )" "HOLDS standing"
rigAssert "a standing deny-write row takes the write tools of its path away, both of them" "$( rigHolds magic-tester Edit "$rigWs/DNY/locked/a.txt" ):$( rigHolds magic-tester Write "$rigWs/DNY/locked/b.txt" )" "NOT-HOLDS:NOT-HOLDS"
rigAssert "...and leaves the read of it" "$( rigHolds magic-tester Read "$rigWs/DNY/locked/a.txt" )" "HOLDS standing"
rigAssert "a standing deny-read row takes the read tools away, though the write row covers a read" "$( rigHolds magic-tester Read "$rigWs/DNY/secret/a.txt" ):$( rigHolds magic-tester Grep "$rigWs/DNY/secret/a.txt" )" "NOT-HOLDS:NOT-HOLDS"
export MDAT_SKILLSET_ROOT="$rigSkills"
rigAssert "a standing deny-tool row beats the routine's allow of the same tool, in the session that runs it" "$( rigHolds magic-tester RigSpecialTool "" rig-ycow )" "NOT-HOLDS"
rigAssert "the control: without the deny row the routine's allow holds it" "$( rigHolds magic-tester RigControlTool "" rig-ycow )" "HOLDS routine magic-tester.rig-ycow.routine"
export MDAT_SKILLSET_ROOT="$rigSkillsReal"
echo "-- an orchestrator: deny rows over the whole workspace and over the shell tools, and the session's own sandbox stays (epic S18.2) --"
## The orchestrator is a member of the rig only: a skillset of the rig's own holds it beside copies of the real members, so
## nothing is ever written into the real skillset.
rigSkillsOrch="$rigTmp/skills-orch"
mkdir -p "$rigSkillsOrch/keeper-orch" ; printf "x\n" > "$rigSkillsOrch/keeper-orch/keeper-orch.basic.md"
for rigMemberDir in "$rigSkillsReal"/*/ ; do
	rigMemberName="${rigMemberDir%/}" ; rigMemberName="${rigMemberName##*/}"
	[ -e "$rigSkillsOrch/$rigMemberName" ] || rigCopyTree "${rigMemberDir%/}" "$rigSkillsOrch/$rigMemberName" || rigRefuse "the rig could not copy the member $rigMemberName"
done
export MDAT_SKILLSET_ROOT="$rigSkillsOrch"
mkdir -p "$rigWs/.local/agents/spawned/rig-orch/input" "$rigWs/.local/agents/spawned/rig-orch/output" "$rigWs/ORCH"
printf 'x\n' > "$rigWs/ORCH/f.txt"
printf -- '---\nsession-id: rig-orch\nspawn-id: rig-orch\nowner: keeper-orch\nstatus: spawn-started\n---\n' > "$rigWs/.local/agents/spawned/rig-orch/rig-orch.spawn.md"
printf 'keeper-orch:ws:workspace:DenyRead(/%s/**)\nkeeper-orch:ws:workspace:DenyEdit(/%s/**)\nkeeper-orch:ws:workspace:Read(/%s/ORCH/**)\nkeeper-orch:ws:deny:deny-tool:execute\nkeeper-orch:ws:deny:deny-tool:Bash\n' "$rigWs" "$rigWs" "$rigWs" >> "$rigWs/.local/agents/permissions.registry"
rigAssert "the whole workspace is denied to the orchestrator, though a standing row names a folder of it" "$( rigHolds keeper-orch Read "$rigWs/ORCH/f.txt" rig-orch ):$( rigHolds keeper-orch Edit "$rigWs/ORCH/g.txt" rig-orch )" "NOT-HOLDS:NOT-HOLDS"
rigAssert "the shell tools are denied by name" "$( rigHolds keeper-orch execute "" rig-orch ):$( rigHolds keeper-orch Bash "" rig-orch )" "NOT-HOLDS:NOT-HOLDS"
rigAssert "its own sandbox, input and output, is the floor the session adds: no deny row takes it away" "$( rigHolds keeper-orch Read "$rigWs/.local/agents/spawned/rig-orch/input/a.txt" rig-orch ):$( rigHolds keeper-orch Edit "$rigWs/.local/agents/spawned/rig-orch/output/b.txt" rig-orch )" "HOLDS floor:HOLDS floor"
rigAssert "and no sandbox of another session is" "$( rigHolds keeper-orch Read "$rigWs/.local/agents/spawned/rig-other/input/a.txt" rig-orch )" "NOT-HOLDS"
rigAssert "the hint names the deny row, the owner and the way to ask" "$( ( cd "$rigWs" && env MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.Grants.include" ; . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.PermissionHolds.include" ; AgentsToolsPermissionDenyRefusal keeper-orch Read "'"$rigWs"'/ORCH/f.txt" rig-orch' ) | LC_ALL=C grep -c -e 'deny row declared for keeper-orch by the declares of this workspace' )" "1"
rigHarnessReadOut(){ ## acting member, path -- what the harness's Read answers, its first lines
	( cd "$rigWs" && printf '{"path":"%s"}' "$2" | env -u MDAT_DATA_ROOT -u MDAT_SESSION_UNATTENDED -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_AGENT \
		MDAT_SPAWN_SESSION_ID=rig-harness RIG_SCENARIO="$rigTmp" MMDAPP="$rigWs" ${1:+MDAT_SPAWN_AGENT="$1"} \
		bash "$rigHarness" --intern-tool Read 2>/dev/null ) | sed -n 1,3p
}
rigAssert "the harness's Read refuses the orchestrator a file of the workspace, ahead of its roots, with the hint" "$( rigHarnessReadOut keeper-orch "$rigWs/ORCH/f.txt" | LC_ALL=C grep -c 'deny row declared for keeper-orch by the declares of this workspace' )" "1"
rigAssert "and the same file is read by a member with no deny row" "$( rigHarnessReadOut magic-developer "$rigWs/ORCH/f.txt" | LC_ALL=C grep -c 'denied to this session' )" "0"
export MDAT_SKILLSET_ROOT="$rigSkillsReal"
echo "-- the access block of a dispatch: the same layers, said short --"
rigBlock(){ ## member, routine file -- the block, lines joined by |
	( cd "$rigWs" && env MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.Grants.include" ; . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/grants/AgentsTools.PermissionHolds.include" ; AgentsToolsPermissionAccessBlock "$@"' rig-block "$@" ) | LC_ALL=C tr '\n' '|'
}
printf -- '---\nexecutors: keeper-orch\nmaintainers: human-owner\nrequires-session-kind: standalone\naccess-control: participants:deny-tool:RigBlockTool, executors:allow-write:RigBlockDir/**, keeper-other:allow-tool:RigNotMine, participants:allow-tool:RigBlockAdd\n---\n# rig routine for the block\n' > "$rigTmp/block.routine.md"
rigBlockOut="$( rigBlock keeper-orch "$rigTmp/block.routine.md" )"
rigAssert "the standing deny rows of the member are refused tools, reads and writes, and the sandbox is named open" "$( printf '%s' "$rigBlockOut" | LC_ALL=C grep -c -e 'refused tools: .*execute' -e 'refused reads: \*\*' -e 'refused writes: \*\*' -e 'always open: your sandbox' )" 1
rigAssert "the routine's deny joins the refused tools" "$( printf '%s' "$rigBlockOut" | LC_ALL=C grep -c 'refused tools: .*RigBlockTool' )" 1
rigAssert "the routine adds its allow rows for the member, participants and executors, and not another member's" "$( printf '%s' "$rigBlockOut" | LC_ALL=C grep -c -e 'adds tools: RigBlockAdd|' -e 'adds writes: RigBlockDir/\*\*|' )" 1
rigAssert "another member's row is not shown" "$( printf '%s' "$rigBlockOut" | LC_ALL=C grep -c 'RigNotMine' )" 0
rigAssert "the ask line names RequestPermission and the human-owner, last" "$( printf '%s' "$rigBlockOut" | LC_ALL=C grep -c 'to ask for more: call RequestPermission .*human-owner decides.*|$' )" 1
## S21.20 item 20a: the block also names the seats the member may read without asking, so a member
## with no deny row gets that line and then the ask line. The ask line is still the last one said.
rigAssert "a member with no deny row and no routine gets its seat line and then the ask line alone" "$( rigBlock magic-developer "" | LC_ALL=C sed -n 's/^free to read without asking: .*/a seat line/p' )" "a seat line"
rigAssert "and the ask line is still the last thing the block says" "$( rigBlock magic-developer "" | LC_ALL=C grep -c '|to ask for more: call RequestPermission[^|]*|$' )" 1
rigAssert "the human-owner is never refused by a deny row" "$( rigHolds human-owner Edit "$rigWs/DNY/locked/a.txt" )" "HOLDS human-owner"
rigAssert "its member holds Read, Grep and Glob there, standing" \
	"$( rigHolds magic-tester Read "$rigWs/RONLY/r.txt" ):$( rigHolds magic-tester Grep "$rigWs/RONLY/r.txt" ):$( rigHolds magic-tester Glob "$rigWs/RONLY/**" )" "HOLDS standing:HOLDS standing:HOLDS standing"
rigAssert "and no Edit, Write or Execute there" \
	"$( rigHolds magic-tester Edit "$rigWs/RONLY/r.txt" ):$( rigHolds magic-tester Write "$rigWs/RONLY/w.txt" ):$( rigHolds magic-tester Execute "$rigWs/RONLY/run.sh" )" "NOT-HOLDS:NOT-HOLDS:NOT-HOLDS"
rigAssert "another member holds nothing there through it"  "$( rigHolds magic-developer Read "$rigWs/RONLY/r.txt" )" "NOT-HOLDS"
rigAssert "it is a read-grant root of its member"         "$( MMDAPP="$rigWs" AgentsToolsClientAccessReadGrantRoots magic-tester | LC_ALL=C grep -c -x -F "$rigWs/RONLY" )" 1
rigAssert "and no write root, named or not"                "$( MMDAPP="$rigWs" AgentsToolsClientAccessGrantRoots magic-tester | LC_ALL=C grep -c -x -F "$rigWs/RONLY" ):$( MMDAPP="$rigWs" AgentsToolsClientAccessGrantRoots | LC_ALL=C grep -c -x -F "$rigWs/RONLY" )" "0:0"
rigAssert "control: a path nothing grants is not readable" "$( rigHarnessRead magic-tester "$rigWs/ELSE/r.txt" )" refused
rigAssert "the harness reads there"                        "$( rigHarnessRead magic-tester "$rigWs/RONLY/r.txt" )" read
rigAssert "and refuses to write there, as its member"      "$( rigHarnessWrite magic-tester "$rigWs/RONLY/h.txt" )" "ERROR:"
rigAssert "or as a served call with no member"             "$( rigHarnessWrite "" "$rigWs/RONLY/h.txt" )" "ERROR:"
rigAssert "and nothing was written"                        "$( [ -e "$rigWs/RONLY/h.txt" ] && printf written || printf none )" none
## The orchestrator section above is the last one that needs rigSkillsOrch, its overlay of the real members:
## left in place, every call below resolves its floor against the real, full skillset through its copies
## instead of the rig's small fixture (seen live, S17: a plain read stalled for 901s). Back to the fixture.
export MDAT_SKILLSET_ROOT="$rigSkills"

echo "-- harness read roots are per member: the floor, its own Read and Edit rows, nobody else's --"
## The harness serves a member only where its identity file is in the skillset (AgentsUniversalHarness.sh, the served identity);
## without one the call is no member's. The fixture holds the two members this section acts as.
for rigHarnessMember in magic-tester magic-developer ; do
	[ -e "$rigSkills/$rigHarnessMember/$rigHarnessMember.basic.md" ] || printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/$rigHarnessMember/$rigHarnessMember.basic.md"
done
mkdir -p "$rigWs/source" "$rigWs/.local/temp/member/magic-tester"
printf 'rig-ronly-seed\n' > "$rigWs/source/f.txt"
printf 'rig-ronly-seed\n' > "$rigWs/.local/temp/member/magic-tester/f.txt"
printf 'rig-ronly-seed\n' > "$rigWs/DEV/r.txt"
rigAssert "the workspace source is in no member's read floor" "$( rigHarnessRead magic-tester "$rigWs/source/f.txt" )" refused
rigAssert "and its own temp scope"                         "$( rigHarnessRead magic-tester "$rigWs/.local/temp/member/magic-tester/f.txt" )" read
rigAssert "another member's allow-read row reaches nothing for it" "$( rigHarnessRead magic-developer "$rigWs/RONLY/r.txt" )" refused
rigAssert "an Edit row implies read for its own member"    "$( rigHarnessRead magic-developer "$rigWs/DEV/r.txt" )" read
rigAssert "and for no other member"                        "$( rigHarnessRead magic-tester "$rigWs/DEV/r.txt" )" refused
rigAssert "a served call with no member keeps every row"   "$( rigHarnessRead "" "$rigWs/RONLY/r.txt" ):$( rigHarnessRead "" "$rigWs/DEV/r.txt" )" "read:read"
rigReadRefusal="$( LC_ALL=C grep -l -x -F "target: $rigWs/DEV/r.txt" "$rigWs/.local/agents/sessions/rig-harness"/refusal-*.md 2>/dev/null | sed -n 1p )"
rigAssert "a refused read is recorded in the session's store, as a write is" "$( rigField "$rigReadRefusal" tool ):$( rigField "$rigReadRefusal" owner )" "Read:magic-tester"

echo "-- what became of a permission is said in the session's tracking-thread: a pass, a set applied, a set denied --"
## Event-track is configured from here on, so nothing above posts to it. A tracking post into a thread is queued in
## that thread's comms-cache outbox for the comms loop to push (AgentsTools.InternOpEventTrackPost.include), and the
## rig runs no comms loop, so the posts since a mark are those sent and those queued. One message can carry several
## reports (AgentsTools.EventTrackSend.include), so a report is counted where it stands, not by message.
printf 'SLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
## THE OUTBOX'S CLOCK (AgentsTools.EventTrackSend.include): every tracking post waits its 7 s
## window through `date +%s` and `sleep`, so each count below, which waits for the outbox to
## drain (rigTrackSettle), would spend 7 s a window. From here on the window runs on a clock of
## the rig's own, exported into every operation it runs: `date +%s` answers the file, and `sleep`
## advances it by the whole seconds asked and really sleeps a tenth of a second. Every other
## `date` is the real one, so a stamp a grant or a record carries stays a real stamp. A lock's
## one-second retry still yields, so a lock held a moment by a drain apart is waited for.
## The watch dog at the top started before these, and keeps the real sleep.
rigTrackClock="$rigTmp/track.clock"
printf '1000000\n' > "$rigTrackClock"
date(){
	if [ "$#" -eq 1 ] && [ "$1" = '+%s' ] ; then cat "$rigTrackClock" ; else command date "$@" ; fi
}
sleep(){
	local sleepWhole="${1:-0}" sleepNext
	sleepWhole="${sleepWhole%%.*}"
	case "$sleepWhole" in ''|*[!0123456789]*) sleepWhole=0 ;; esac
	sleepNext="$( mktemp "$rigTrackClock.XXXXXX" )" && printf '%s\n' "$(( $( cat "$rigTrackClock" ) + sleepWhole ))" > "$sleepNext" && mv -f "$sleepNext" "$rigTrackClock"
	command sleep 0.1
}
export rigTrackClock
export -f date sleep
rigTrackOn=1
rigTrackFrom=0
rigTrackMark(){
	rigTrackSettle
	rigTrackFrom="$( cat "$rigTmp/posts" 2>/dev/null || echo 0 )"
	local markFile
	: > "$rigTmp/track.mark"
	for markFile in "$rigWs"/.local/cache/comms/slack/*/outbox.messages.txt ; do
		[ ! -f "$markFile" ] || printf '%s\t%s\n' "$( LC_ALL=C awk 'END { print NR + 0 ; }' "$markFile" )" "$markFile" >> "$rigTmp/track.mark"
	done
}
rigTrackPosts(){ ## fixed text... -> how often the first stands in the posts since the mark, sent or queued, that hold every one
	local trackNo=$(( rigTrackFrom + 1 )) trackText trackFile trackFrom trackTexts=()
	rigTrackSettle
	{
		while [ -f "$rigTmp/post.$trackNo" ] ; do
			LC_ALL=C tr '\n' ' ' < "$rigTmp/post.$trackNo" ; printf '\n'
			trackNo=$(( trackNo + 1 ))
		done
		for trackFile in "$rigWs"/.local/cache/comms/slack/*/outbox.messages.txt ; do
			[ -f "$trackFile" ] || continue
			trackFrom="$( LC_ALL=C awk -F'\t' -v want="$trackFile" '$2 == want { print $1 ; exit ; }' "$rigTmp/track.mark" 2>/dev/null )"
			LC_ALL=C tail -n "+$(( ${trackFrom:-0} + 1 ))" "$trackFile"
		done
	} > "$rigTmp/track.posts"
	for trackText in "$@" ; do trackTexts+=( "RIG_TRACK_TEXT_$(( ${#trackTexts[@]} + 1 ))=$trackText" ) ; done
	env ${trackTexts[@]+"${trackTexts[@]}"} RIG_TRACK_TEXTS="$#" LC_ALL=C awk '
		{
			for ( textAt = 1 ; textAt <= ENVIRON["RIG_TRACK_TEXTS"] + 0 ; textAt++ ) if ( ! index( $0, ENVIRON["RIG_TRACK_TEXT_" textAt] ) ) next ;
			postRest = $0 ; firstText = ENVIRON["RIG_TRACK_TEXT_1"] ;
			while ( ( textPos = index( postRest, firstText ) ) > 0 ) { hitCount++ ; postRest = substr( postRest, textPos + length( firstText ) ) ; }
		}
		END { print hitCount + 0 ; }' "$rigTmp/track.posts" | LC_ALL=C tr -d '\n'
}
rigTrackMark
RIG_OP_AGENT=magic-developer RIG_OP_SESSION=rig-dev
rigOp --pass-permission --team-member magic-developer --to magic-tester --tool Write --target "$rigWs/DEV/track/**" --kind session
RIG_OP_AGENT="" RIG_OP_SESSION=""
rigAssert "a pass is written"                              "$( LC_ALL=C sed -n 's/^GRANT: \([a-z]*\) .*/\1/p' "$rigTmp/op.out" )" session
rigAssert "and said in one grant post: the call, who passed it, to whom, how far" \
	"$( rigTrackPosts '✅ permission granted' 'tool: `Write`' "target: \`$rigWs/DEV/track/**\`" 'granted by: magic-developer · member: magic-tester · scope: session, passed on' ):$( rigTrackPosts '✅ permission granted' )" "1:1"
rigTrackThread="$( cat "$rigWs/.local/agents/sessions/rig-cow/event-track.thread" 2>/dev/null )"
rigAssert "it opens the tracking-thread of the session the grant is written in, recorded once" "${rigTrackThread#*:}:$( LC_ALL=C grep -c -F '"thread_ts"' "$rigTmp/post.$(( rigTrackFrom + 1 ))" )" "1700000001.00010$(( rigTrackFrom + 1 )):0"
rigTrackMark
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord
## An entry no participant holds, so the set is really asked: bare WebFetch granted on task-rig above covers every target.
rigOp --request-permission-set --team-member magic-coordinator task-rig --entry "Write:$rigWs/ELSE/set.txt" --scope task --session-id rig-cow \
	--participant magic-coordinator --participant magic-developer --participant magic-tester
RIG_OP_AGENT="" RIG_OP_SESSION=""
rigTrackSet="$( LC_ALL=C sed -n 's/^PERMISSION-SET: asked //p' "$rigTmp/op.out" )"
[ -n "$rigTrackSet" ] || rigRefuse "the rig asked for no permission set to apply"
## The participants the set is for, as the request itself said them.
rigTrackParts="$( LC_ALL=C sed -n 's/^PARTICIPANTS: //p' "$rigTmp/op.out" )"
rigTrackPartCount="$( printf '%s\n' $rigTrackParts | LC_ALL=C grep -c . )"
rigAssert "the set is for the members it names, the three of the rig" \
	"$( [ "$rigTrackPartCount" -ge 3 ] && printf enough || printf few ):$( printf '%s\n' $rigTrackParts | LC_ALL=C grep -c -x -e magic-coordinator -e magic-developer -e magic-tester )" "enough:3"
rigAssert "asking for a set posts no grant"                "$( rigTrackPosts '✅ permission granted' )" 0
RIG_OP_SESSION=rig-human rigOp --answer-escalation --team-member human-owner "$rigTrackSet" allow-set
rigAssert "a set applied"                                  "$( rigHas "$rigTmp/op.out" "ESCALATION: $rigTrackSet answered" ):$( rigHas "$rigTmp/op.out" 'GRANT: set ' )" "yes:yes"
rigAssert "is said in one grant post for each participant, in that same thread" \
	"$( rigTrackPosts '✅ permission granted' "permission set $rigTrackSet, 1 permission(s)" "\"thread_ts\":\"${rigTrackThread#*:}\"" ):$( rigTrackPosts '✅ permission granted' )" "$rigTrackPartCount:$rigTrackPartCount"
for rigTrackPart in $rigTrackParts ; do
	rigAssert "one names $rigTrackPart, who granted it and how far" "$( rigTrackPosts "granted by: human-owner · member: $rigTrackPart · scope: set, task task-rig" )" 1
done
rigAssert "and no denial post"                             "$( rigTrackPosts '❌ permission denied' )" 0
rigTrackMark
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord
## An entry no participant holds, for the same reason as the set above.
rigOp --request-permission-set --team-member magic-coordinator task-rig --entry "cred:rig-deny-token" --scope session --session-id rig-cow
RIG_OP_AGENT="" RIG_OP_SESSION=""
rigTrackDenied="$( LC_ALL=C sed -n 's/^PERMISSION-SET: asked //p' "$rigTmp/op.out" )"
[ -n "$rigTrackDenied" ] || rigRefuse "the rig asked for no permission set to deny"
RIG_OP_SESSION=rig-human rigOp --answer-escalation --team-member human-owner "$rigTrackDenied" deny
rigAssert "a set denied"                                   "$( rigHas "$rigTmp/op.out" "ESCALATION: $rigTrackDenied answered" ):$( rigField "$rigWs/.local/agents/pending/$rigTrackDenied.md" verdict )" "yes:deny"
rigAssert "is said in one denial post in that same thread: the set, who denied it, who asked" \
	"$( rigTrackPosts '❌ permission denied' "permission set $rigTrackDenied, 1 permission(s)" 'denied by: human-owner · member: magic-coordinator' "\"thread_ts\":\"${rigTrackThread#*:}\"" ):$( rigTrackPosts '❌ permission denied' )" "1:1"
rigAssert "with no grant post, and no grant"               "$( rigTrackPosts '✅ permission granted' ):$( rigGrantRead magic-tester rig-tester cred rig-deny-token )" "0:"
## A target is shown to a person by its location root, <place>:<relative path>, where it lies
## in a registered place, and as given where it lies in none. The rig workspace is registered
## as a place only now, so the pass above showed its target as given.
printf '%s\t%s\t%s\t%s\t%s\n' rig-ws workspace read-write "$rigWs" workspace > "$rigWs/.local/agents/directories.registry"
rigTrackMark
rigPlaceRefusal="$( rigRefusal magic-tester rig-tester Write "$rigWs/ELSE/place.txt" )"
[ -n "$rigPlaceRefusal" ] || rigRefuse "the rig logged no refusal in the registered place"
rigAssert "a refusal in a registered place shows its target by the place, and no absolute path" \
	"$( rigTrackPosts '🚫 refusal' 'target: `rig-ws:ELSE/place.txt`' ):$( rigTrackPosts "$rigWs/ELSE" )" "1:0"
rigAssert "its record keeps the exact target"              "$( rigField "$rigWs/.local/agents/sessions/rig-tester/$rigPlaceRefusal.md" target )" "$rigWs/ELSE/place.txt"
rigTrackMark
rigAssert "control: its grant is written from that record" "$( rigGrantOpen human-owner rig-tester "$rigPlaceRefusal" session )" "0 GRANT:"
rigAssert "the grant post shows the place too, and no absolute path" \
	"$( rigTrackPosts '✅ permission granted' 'target: `rig-ws:ELSE/place.txt`' ):$( rigTrackPosts "$rigWs/ELSE" )" "1:0"
rigAssert "and the grant admits the exact path"            "$( rigGrantRead magic-tester rig-tester Write "$rigWs/ELSE/place.txt" )" session
rigTrackMark
rigHelperScript AgentsTools.InternOpPermission.include AgentsToolsPermissionAnswerPost denial magic-tester "$rigWs/.local/agents/sessions/rig-tester" rig-tester refusal-rig Write "$rigWs/ELSE/other.txt" magic-coordinator | rigOp --intern-mcp-execute
rigAssert "a denial post shows the place too, and no absolute path" \
	"$( rigTrackPosts '❌ permission denied' 'target: `rig-ws:ELSE/other.txt`' ):$( rigTrackPosts "$rigWs/ELSE" )" "1:0"
rigTrackMark
rigRefusal magic-tester rig-tester Write /nowhere/rig-outside/x.txt > /dev/null
rigAssert "a target in no registered place is shown as given" "$( rigTrackPosts '🚫 refusal' 'target: `/nowhere/rig-outside/x.txt`' )" 1
rm -f "$rigWs/.local/agents/directories.registry"
rigAssert "the session still has the one tracking-thread"  "$( cat "$rigWs/.local/agents/sessions/rig-cow/event-track.thread" 2>/dev/null )" "$rigTrackThread"

echo "-- the permission set post: grouped by place, each place once by its location root, and what it is about --"
## A session rig-set of three participants, each spawn on its own host with its own
## description; a dispatch that tracks a task; the rig workspace registered as the place rig-ws.
printf '%s\t%s\t%s\t%s\t%s\n' rig-ws workspace read-write "$rigWs" workspace > "$rigWs/.local/agents/directories.registry"
mkdir -p "$rigWs/.local/agents/spawned/rig-set"
rigSetRecord(){ ## spawn id, owner, host, description (may be empty), further header lines (may be empty)
	printf -- '---\nsession-id: rig-set\nspawn-id: %s\nowner: %s\nhost: %s\n%s%sstatus: spawn-started\n---\n\n# Spawn session\n' \
		"$1" "$2" "$3" "${4:+description: $4$'\n'}" "${5:-}" > "$rigWs/.local/agents/spawned/rig-set/$1.spawn.md"
}
rigSetRecord rig-set magic-coordinator rig-host-a 'rework the vars loader' $'session-thread: CRIG00001:1700000000.000500\n'
## The developer's spawn of that session runs on this host, live: what it holds counts as held.
rigSetRecord rig-set-dev magic-developer "$rigHost" 'change the loader code'
rigLive rig-set-dev
## A task set is for the members it names: these three, in the requests below that say so.
rigSetThree=( --participant magic-coordinator --participant magic-developer --participant magic-tester )
rigSetRecord rig-set-tester magic-tester rig-host-c 'check it against the samples'
## A run of a session that is no spawn of rig-set, for the sibling that must not wait on rig-set's own ask:
## a run of the asking session's own, at spawned/rig-set/rig-set-dev.spawn.md, is inside it and may wait.
mkdir -p "$rigWs/.local/agents/spawned/rig-else"
printf -- '---\nsession-id: rig-else\nspawn-id: rig-else-dev\nhost: %s\nowner: magic-developer\nstatus: spawn-started\n---\n\n# Spawn session\n' \
	"$rigHost" > "$rigWs/.local/agents/spawned/rig-else/rig-else-dev.spawn.md"
printf -- '---\nstatus: task\nowner: magic-developer\nparticipants: magic-developer\n---\n\n# Fix the vars loader\n\nThe loader drops a variable whose value holds an equals sign. It must keep the whole value! Add a check for it. Then run the suite? A fifth sentence that must not show.\n' \
	| rigOwnerBoardPut running "task-rig-set.md"
printf -- '---\nstatus: dispatch-started\nowner: magic-developer\nsession-id: rig-set\ntracks: task-rig-set\n---\n\n# Spawn-proxy dispatch: magic-developer\n\n## Brief\n\nthe brief of the dispatch.\n' \
	| rigOwnerBoardPut running "dispatch-rig-set.md"
## The body as posted: the request's record keeps it, under its own heading.
rigSetBody(){ ## pending id
	LC_ALL=C awk 'inBody { print ; } $0 == "# Question asked" { inBody = 1 ; }' "$rigWs/.local/agents/pending/$1.md" 2>/dev/null | LC_ALL=C awk 'NF || seen { seen = 1 ; print ; }'
}
rigSetAsk(){ ## item, request options... -> the pending id
	RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord
	rigOp --request-permission-set --team-member magic-coordinator "$@"
	RIG_OP_AGENT="" RIG_OP_SESSION=""
	LC_ALL=C sed -n 's/^PERMISSION-SET: asked //p' "$rigTmp/op.out"
}
rigSetHost="$( hostname -s 2>/dev/null || echo unknown )"
## A purpose for each of two places, tools given out of order, one place in no registry, one entry held.
rigSetId="$( rigSetAsk dispatch-rig-set --entry "Write:$rigWs/SETP/**" --entry "Read:$rigWs/SETP/**" --entry "Glob:$rigWs/SETP/**" --entry "Edit:$rigWs/SETP/**" --entry "Grep:$rigWs/SETP/**" \
	--purpose 'need to read some files' --entry "Write:$rigWs/SETQ/**" --entry "Read:$rigWs/SETQ/**" --purpose 'want to update vars there' \
	--entry 'Read:/nowhere/rig-set/**' --entry "Edit:$rigWs/DEV/held/**" --scope task --session-id rig-set "${rigSetThree[@]}" )"
[ -n "$rigSetId" ] || rigRefuse "the rig's permission set request asked nothing: $( head -2 "$rigTmp/op.err" )"
rigSetBody "$rigSetId" > "$rigTmp/set.body"
rigAssert "five tools on one place are one line, two places two lines each with its own tools in one fixed order, and a target in no place keeps its path" \
	"$( LC_ALL=C awk '$0 == "**🔑 Asked for**" { on = 1 ; next ; } on && /^$/ { exit ; } on && /^- / { print ; }' "$rigTmp/set.body" | LC_ALL=C tr '\n' '|' )" \
	'- `rig-ws:SETP/**` — Read, Grep, Glob, Edit, Write|- `rig-ws:SETQ/**` — Read, Write|- `/nowhere/rig-set/**` — Read|'
rigAssert "each purpose is right under its place, first after the question, and a place with none has no such line" \
	"$( sed -n '3,10p' "$rigTmp/set.body" | LC_ALL=C tr '\n' '|' )" \
	'May the participants have these, for this task only?||**🔑 Asked for**|- `rig-ws:SETP/**` — Read, Grep, Glob, Edit, Write|  - need to read some files|- `rig-ws:SETQ/**` — Read, Write|  - want to update vars there|- `/nowhere/rig-set/**` — Read|'
rigAssert "what is held is grouped the same way, with its holder" \
	"$( LC_ALL=C awk '$0 == "**✅ Already held, passed on by the holder**" { on = 1 ; next ; } on && /^$/ { exit ; } on { print ; }' "$rigTmp/set.body" | LC_ALL=C tr '\n' '|' )" '- `rig-ws:DEV/held/**` — Edit (magic-developer)|'
rigAssert "no absolute path of the place is anywhere in the post, no separate list of places, and no line is written twice" \
	"$( LC_ALL=C grep -c -F "$rigWs" "$rigTmp/set.body" ):$( LC_ALL=C grep -c -e 'Places' -e ' is rig-ws:' "$rigTmp/set.body" ):$( LC_ALL=C grep . "$rigTmp/set.body" | LC_ALL=C sort | LC_ALL=C uniq -d | LC_ALL=C grep -c . )" "0:0:0"
rigAssert "with a purpose given the task is its title with both names, and no longer text" \
	"$( LC_ALL=C awk '$0 == "**🗂 Task**" { on = 1 ; next ; } on && /^$/ { exit ; } on { print ; }' "$rigTmp/set.body" | LC_ALL=C tr '\n' '|' )" 'Fix the vars loader|`task-rig-set` · `dispatch-rig-set`|'
rigAssert "the session: what the spawn that started it said it is for, first, then its short id and its thread" \
	"$( LC_ALL=C awk '$0 == "**🧵 Session**" { on = 1 ; next ; } on && /^$/ { exit ; } on { print ; }' "$rigTmp/set.body" )" 'rework the vars loader · `rig-set` · `CRIG00001:1700000000.000500`'
rigAssert "each participant with the host its spawn runs on and what it was brought in for" \
	"$( LC_ALL=C awk '$0 == "**👥 Participants**" { on = 1 ; next ; } on && /^$/ { exit ; } on { print ; }' "$rigTmp/set.body" | LC_ALL=C sort | LC_ALL=C tr '\n' '|' )" \
	"- magic-coordinator · host rig-host-a — rework the vars loader|- magic-developer · host $rigHost — change the loader code|- magic-tester · host rig-host-c — check it against the samples|"
rigAssert "who asks and where, and how to answer, said once with whom an allow reaches" \
	"$( LC_ALL=C awk '$0 == "**🙋 Asked by**" { on = 1 ; next ; } on { print ; }' "$rigTmp/set.body" | LC_ALL=C tr '\n' '|' )" \
	"magic-coordinator · $rigSetHost / ${rigWs##*/}||**✅ How to answer**|- click ❌ to deny, or 🔓 to allow the set: an allow gives these to every participant listed|- or reply \`allow-set\`, \`deny\`, or \`edit:\` followed by the change|- the word first; a comment after a comma, or on the next lines|"
rigAssert "the post that went out is that body, to the human-owner" \
	"$( LC_ALL=C grep -l -F 'rig-ws:SETP/**' "$rigTmp"/post.[0-9]* 2>/dev/null | LC_ALL=C awk 'END { print NR ; }' ):$( rigField "$rigWs/.local/agents/pending/$rigSetId.md" kind ):$( rigField "$rigWs/.local/agents/pending/$rigSetId.md" address-to )" "1:permission-set:human-owner"
rigAssert "the record keeps every entry exactly as asked, with its exact target, and each purpose with its place" \
	"$( LC_ALL=C grep -c -x -F "entry: Write:$rigWs/SETP/**" "$rigWs/.local/agents/pending/$rigSetId.set" ):$( LC_ALL=C grep -c '^entry: ' "$rigWs/.local/agents/pending/$rigSetId.set" ):$( LC_ALL=C grep -c -x -F "purpose: $rigWs/SETP/**"$'\t''need to read some files' "$rigWs/.local/agents/pending/$rigSetId.set" ):$( LC_ALL=C grep -c -x -F "purpose: $rigWs/SETQ/**"$'\t''want to update vars there' "$rigWs/.local/agents/pending/$rigSetId.set" ):$( LC_ALL=C grep -c '^purpose: ' "$rigWs/.local/agents/pending/$rigSetId.set" )" "1:8:1:1:2"
RIG_OP_SESSION=rig-human rigOp --answer-escalation --team-member human-owner "$rigSetId" allow-set
rigAssert "an allow-set still writes the grants: every extra, for every participant, by its exact path" \
	"$( rigHas "$rigTmp/op.out" 'GRANT: set 24 entries for ' ):$( rigGrantRead magic-tester rig-set-tester Write "$rigWs/SETP/a/b.txt" ):$( rigGrantRead magic-developer rig-set-dev Read "$rigWs/SETQ/c.txt" ):$( rigGrantRead magic-tester rig-set-tester Read /nowhere/rig-set/x ):$( rigGrantRead magic-tester rig-set-tester Edit "$rigWs/DEV/held/x" )" "yes:task:task:task:"
rigAssert "and the set grant record says what each place's access is for" \
	"$( cat "$rigWs/.local/agents/sessions/rig-set"/set-*.md 2>/dev/null | LC_ALL=C grep -c -x -F -- "- $rigWs/SETP/**: need to read some files" )" 3
## No purpose, and no description on the dispatch: the task's own text stands in, cut at a sentence end.
rigSetId="$( rigSetAsk dispatch-rig-set --entry "Read:$rigWs/SETR/**" --scope task --session-id rig-set "${rigSetThree[@]}" )"
rigSetBody "$rigSetId" > "$rigTmp/set.body"
rigAssert "a request with no purpose is asked as any other" "$( [ -n "$rigSetId" ] && printf asked || printf refused ):$( LC_ALL=C grep -c '^  - ' "$rigTmp/set.body" ):$( LC_ALL=C grep -c '^purpose: ' "$rigWs/.local/agents/pending/$rigSetId.set" 2>/dev/null )" "asked:0:0"
rigAssert "with no purpose the task shows its title, both names and its first paragraph, four sentences at most, cut at a sentence end" \
	"$( LC_ALL=C awk '$0 == "**🗂 Task**" { on = 1 ; next ; } on && /^$/ { exit ; } on { print ; }' "$rigTmp/set.body" | LC_ALL=C tr '\n' '|' )" \
	'Fix the vars loader|`task-rig-set` · `dispatch-rig-set`|The loader drops a variable whose value holds an equals sign. It must keep the whole value! Add a check for it. Then run the suite?|'
rigAssert "and it still says the session, the participants with their hosts, who asks and the scope" \
	"$( LC_ALL=C grep -c -e '`rig-set` · ' -e ' · host rig-host-c' -e "^magic-coordinator · $rigSetHost / " -e 'for this task only' "$rigTmp/set.body" )" 4
## A description the spawner gave for the dispatch leads that longer text.
printf -- '---\nstatus: dispatch-started\nowner: magic-developer\nsession-id: rig-set\ntracks: task-rig-set\ndescription: bring the loader in line with the vars file\n---\n\n# Spawn-proxy dispatch: magic-developer\n\n## Brief\n\nthe brief of the dispatch.\n' \
	| rigOwnerBoardPut running "dispatch-rig-set.md"
rigSetId="$( rigSetAsk dispatch-rig-set --entry "Read:$rigWs/SETS/**" --scope session --session-id rig-set )"
rigSetBody "$rigSetId" > "$rigTmp/set.body"
rigAssert "the spawner's own description of the dispatch is that text where one was stored, and a session scope is said in its own words" \
	"$( LC_ALL=C awk '$0 == "**🗂 Task**" { on = 1 ; next ; } on && /^$/ { exit ; } on { print ; }' "$rigTmp/set.body" | LC_ALL=C tail -n 1 ):$( sed -n 3p "$rigTmp/set.body" )" \
	'bring the loader in line with the vars file:May the participants have these, for this session only?'
## An item with no title, a request with no session: what there is, and no empty heading.
rigOwnerBoardWrite running "task-rig-bare.md" -- '---\nstatus: task\nowner: magic-tester\n---\n\nno heading here.\n'
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=""
rigOp --request-permission-set --team-member magic-coordinator task-rig-bare --entry "Read:/nowhere/rig-bare/**" --scope task --session-id ''
RIG_OP_AGENT=""
rigSetId="$( LC_ALL=C sed -n 's/^PERMISSION-SET: asked //p' "$rigTmp/op.out" )"
rigSetBody "$rigSetId" > "$rigTmp/set.body"
rigAssert "an item with no title and no session: its name, its participant and who asks, and no heading with nothing under it" \
	"$( LC_ALL=C grep -c -x -F '`task-rig-bare`' "$rigTmp/set.body" ):$( LC_ALL=C grep -c -e 'Session' -e ' · host ' "$rigTmp/set.body" ):$( LC_ALL=C grep -c -x -F -- '- magic-tester' "$rigTmp/set.body" ):$( LC_ALL=C awk '/^\*\*/ { head = 1 ; next ; } head && /^$/ { empty++ ; } { head = 0 ; } END { print empty + 0 ; }' "$rigTmp/set.body" )" "1:0:1:0"
## The session's thread is a link where the workspace's address is configured.
printf 'SLACK_WORKSPACE_DOMAIN=rig-team.slack.com\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
rigSetId="$( rigSetAsk dispatch-rig-set --entry "Read:$rigWs/SETT/**" --scope task --session-id rig-set "${rigSetThree[@]}" )"
rigSetBody "$rigSetId" > "$rigTmp/set.body"
rigAssert "the session's thread is a link where the workspace's address is configured" \
	"$( LC_ALL=C awk '$0 == "**🧵 Session**" { on = 1 ; next ; } on && /^$/ { exit ; } on { print ; }' "$rigTmp/set.body" )" 'rework the vars loader · `rig-set` · [thread](https://rig-team.slack.com/archives/CRIG00001/p1700000000000500)'
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord
rigOp --request-permission-set --team-member magic-coordinator dispatch-rig-set --purpose 'a purpose with no entry before it' --entry "Read:$rigWs/SETU/**" --scope task --session-id rig-set || :
RIG_OP_AGENT="" RIG_OP_SESSION=""
rigAssert "a purpose that follows no entry is refused, said plainly, and nothing is posted for it" "$( rigHas "$rigTmp/op.err" 'follows the --entry options of the place it is for' ):$( LC_ALL=C grep -c '^PERMISSION-SET: ' "$rigTmp/op.out" )" "yes:0"
rm -f "$rigWs/.local/agents/directories.registry"

echo "-- the permission set by click: the cross denies, the unlock allows the set, nothing else grants --"
## The prompt's own thread as Slack returns it: the prompt, with the reactions a scenario puts on it.
rigSetThread(){ ## pending id, reactions (a JSON list body, may be empty)
	local threadTs
	threadTs="$( rigField "$rigWs/.local/agents/pending/$1.md" question-ts )"
	## The prompt is the team's own post: the rig's own account (URIGSELF1, the fake Slack's auth.test) posted it and placed its answer emoji.
	printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGSELF1","text":"the set"%s}],"has_more":false}\n' "$threadTs" "${2:+,\"reactions\":[$2]}" > "$rigTmp/replies.$threadTs.json"
}
rigSetClick(){ ## emoji name, users (a JSON list body)
	printf '{"name":"%s","count":1,"users":[%s]}' "$1" "$2"
}
rigSetRead(){ ## pending id -- the read, as the asker's wait makes it
	RIG_OP_AGENT="" RIG_OP_SESSION=""
	rigOp --intern-op-escalation-read magic-coordinator "$1"
}
rigSetReacted="$( LC_ALL=C awk 'END { print NR + 0 ; }' "$rigTmp/reactions" 2>/dev/null || printf 0 )"
rigSetIdC="$( rigSetAsk dispatch-rig-set --entry "Read:$rigWs/SETC/**" --scope task --session-id rig-set "${rigSetThree[@]}" )"
[ -n "$rigSetIdC" ] || rigRefuse "the rig's permission set request asked nothing: $( head -2 "$rigTmp/op.err" )"
rigSetFileC="$rigWs/.local/agents/pending/$rigSetIdC.md"
rigAssert "the two click answers are placed under the prompt, the cross then the unlock" \
	"$( LC_ALL=C awk -v want="$( rigField "$rigSetFileC" question-ts )" -v before="${rigSetReacted:-0}" 'NR > before && $1 == want { printf "%s ", $2 ; }' "$rigTmp/reactions" 2>/dev/null )" "x unlock "
rigAssert "and the post names them, with the typed answers" \
	"$( rigSetBody "$rigSetIdC" | LC_ALL=C grep -c -x -F -e '- click ❌ to deny, or 🔓 to allow the set: an allow gives these to every participant listed' -e '- or reply `allow-set`, `deny`, or `edit:` followed by the change' )" 2
rigSetThread "$rigSetIdC" "$( rigSetClick x '"URIGSELF1"' ),$( rigSetClick unlock '"URIGSELF1"' ),$( rigSetClick +1 '"URIGOWNER"' ),$( rigSetClick ok '"URIGOWNER"' )"
rigSetRead "$rigSetIdC"
rigAssert "the emoji the tooling placed, a thumbs up and an ok grant nothing: the set stays open" \
	"$( rigHas "$rigTmp/op.out" "ESCALATION: $rigSetIdC open" ):$( rigField "$rigSetFileC" status ):$( rigGrantRead magic-tester rig-set-tester Read "$rigWs/SETC/a.txt" )" "yes:reply-pending:"
rigSetThread "$rigSetIdC" "$( rigSetClick x '"URIGSELF1"' ),$( rigSetClick unlock '"URIGSELF1","URIGOWNER"' )"
rigSetRead "$rigSetIdC"
rigAssert "the owner's click on the unlock allows the set, and its grants are written" \
	"$( rigHas "$rigTmp/op.out" "ESCALATION: $rigSetIdC answered" ):$( rigHas "$rigTmp/op.out" 'VERDICT: allow-set' ):$( rigGrantRead magic-tester rig-set-tester Read "$rigWs/SETC/a.txt" )" "yes:yes:task"
## An apply that stopped after the set was granted, before its record closed, is completed by
## the next read: the set is applied a second time there, and writes nothing twice.
rigSetCounts(){ ## -> "<grant lines>:<set records>:<Decisions lines naming the request>:<access-control rows>"
	printf '%s:%s:%s:%s' "$( LC_ALL=C grep -c -F 'SETC' "$rigWs/.local/agents/sessions/rig-set/grants" 2>/dev/null )" \
		"$( LC_ALL=C grep -l -x -F "escalation: $rigSetIdC" "$rigWs/.local/agents/sessions/rig-set"/set-*.md 2>/dev/null | LC_ALL=C awk 'END { print NR + 0 ; }' )" \
		"$( cat "$rigData"/board/*/dispatch-rig-set.md "$rigData"/board/*/task-rig-set.md 2>/dev/null | LC_ALL=C grep -c -F "($rigSetIdC" )" \
		"$( cat "$rigData"/board/*/dispatch-rig-set.md "$rigData"/board/*/task-rig-set.md 2>/dev/null | LC_ALL=C grep '^access-control: ' | LC_ALL=C tr ',' '\n' | LC_ALL=C grep -c -F 'SETC' )"
}
rigSetBefore="$( rigSetCounts )"
rigAssert "control: the set was applied once, and its note is marked applied" "$( [ "${rigSetBefore%%:*}" -gt 0 ] && printf granted || printf none ):$( [ -f "${rigSetFileC%.md}.answered/verdict.applied" ] && printf applied || printf none )" "granted:applied"
mv "${rigSetFileC%.md}.answered/verdict.applied" "${rigSetFileC%.md}.answered/verdict"
## An apply that stops before its record closes leaves the record and its sidecars in pending/: the rig puts them back there, as a stop at that point would have left them.
for rigBackOne in "$rigWs/.local/agents/pending/closed/$rigSetIdC".* ; do
	[ -e "$rigBackOne" ] && mv -f "$rigBackOne" "$rigWs/.local/agents/pending/${rigBackOne##*/}"
done
LC_ALL=C awk '$0 == "status: reply-received" && ! reopened { print "status: reply-pending" ; reopened = 1 ; next ; } { print ; }' "$rigSetFileC" > "$rigSetFileC.new" && mv "$rigSetFileC.new" "$rigSetFileC"
rigSetPosts="$( rigCalls chat.postMessage )"
rigSetRead "$rigSetIdC"
rigAssert "a set applied again by the read that completes a stopped apply writes nothing twice, and posts nothing" \
	"$( rigHas "$rigTmp/op.out" "ESCALATION: $rigSetIdC answered" ):$( rigField "$rigSetFileC" status ):$( rigSetCounts ):$(( $( rigCalls chat.postMessage ) - rigSetPosts ))" "yes:reply-received:$rigSetBefore:0"
rigSetIdD="$( rigSetAsk dispatch-rig-set --entry "Read:$rigWs/SETD/**" --scope task --session-id rig-set "${rigSetThree[@]}" )"
rigSetThread "$rigSetIdD" "$( rigSetClick unlock '"URIGOWNER"' ),$( rigSetClick x '"URIGOWNER"' )"
rigSetRead "$rigSetIdD"
rigAssert "the cross denies, beside an unlock too, and nothing is granted" \
	"$( rigHas "$rigTmp/op.out" 'VERDICT: deny' ):$( rigField "$rigWs/.local/agents/pending/$rigSetIdD.md" status ):$( rigGrantRead magic-tester rig-set-tester Read "$rigWs/SETD/a.txt" )" "yes:reply-received:"

echo "-- a set answered: its participants are told once in the session thread, and the answer is confirmed once in its own thread --"
rigThree="magic-coordinator, magic-developer, magic-tester"
rigAssert "an allowed set: one line for all its participants, in the session's thread" \
	"$( rigSaid "Permission set \`${rigSetIdC:0:8}\` is allowed by human-owner: 1 permission(s), for this task only, are granted to $rigThree. A call refused before can be made again." '"thread_ts":"1700000000.000500"' )" 1
rigAssert "and one confirmation in the prompt's own thread: what was read, by whom, what is granted, to whom, how far" \
	"$( rigSaid "Read: \`allow-set\` by human-owner. Granted: 1 permission(s) to $rigThree, for this task only." "\"thread_ts\":\"$( rigField "$rigSetFileC" question-ts )\"" )" 1
rigAssert "a denied set: one line in the session's thread saying nothing is granted" \
	"$( rigSaid "Permission set \`${rigSetIdD:0:8}\` is denied by human-owner: nothing is granted to $rigThree." '"thread_ts":"1700000000.000500"' )" 1
rigAssert "and one confirmation in the prompt's own thread: the deny, by whom, and that nothing is granted" \
	"$( rigSaid "Read: \`deny\` by human-owner. Nothing is granted to $rigThree." "\"thread_ts\":\"$( rigField "$rigWs/.local/agents/pending/$rigSetIdD.md" question-ts )\"" )" 1
rigSetPosts="$( rigCalls chat.postMessage )"
rigSetRead "$rigSetIdD" ; rigSetRead "$rigSetIdC"
rigAssert "a later read of an answered set says neither again" "$(( $( rigCalls chat.postMessage ) - rigSetPosts ))" 0

echo "-- a read says open, returned and unreadable apart; an allow that cannot be applied is said in the thread, once --"
rigPermissionAskAt(){ ## owner, session, refusal id, thread ts -- a permission asked in a thread of its own
	printf '# Permission\n\nMay I?\n' | ( cd "$rigWs" && env -u MDAT_SPAWN_AGENT MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" RIG_SCENARIO="$rigTmp" bash "$rigTools" \
		--intern-op-pending-reply-open "$1" --to CRIG00001 --session-id "$2" --kind permission --address-to magic-coordinator \
		--refusal-id "$3" --channel CRIG00001 --question-ts "$4" --thread-ts "$4" --addressees URIGOWNER --asking-accounts ' URIGSELF1 ' 2>/dev/null )
}
rigThreadOf(){ ## thread ts, further messages (a JSON list body, may be empty), reactions on the question (a JSON list body, may be empty)
	printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGSELF1","text":"the question"%s}%s],"has_more":false}\n' "$1" "${3:+,\"reactions\":[$3]}" "${2:+,$2}" > "$rigTmp/replies.$1.json"
}
rigIdO="$( rigRefusal magic-tester rig-tester Write "$rigWs/ELSE/o.txt" )"
rigPendO="$( rigPermissionAskAt magic-tester rig-tester "$rigIdO" 1700000000.000777 )"
[ -n "$rigPendO" ] || rigRefuse "no escalation record could be opened in a thread of its own"
rigReadRc=0 ; rigOp --intern-op-escalation-read magic-tester "$rigPendO" || rigReadRc=$?
rigAssert "a thread that cannot be read is an error: the conversation, the identity it was read with and Slack's error, never RETURNED and never open" \
	"$rigReadRc:$( rigHas "$rigTmp/op.err" "whether $rigPendO is answered is NOT known: the thread CRIG00001:1700000000.000777 could not be read as member magic-tester: rig_no_replies" ):$( rigHas "$rigTmp/op.out" "ESCALATION: $rigPendO unreadable" ):$( LC_ALL=C grep -c -e '^VERDICT: ' -e "^ESCALATION: $rigPendO open" "$rigTmp/op.out" ):$( rigField "$rigWs/.local/agents/pending/$rigPendO.md" status )" "1:yes:yes:0:reply-pending"
rigThreadOf 1700000000.000777 "" "$( rigSetClick x '"URIGSELF1"' ),$( rigSetClick one '"URIGSELF1"' ),$( rigSetClick repeat '"URIGSELF1"' )"
rigReadRc=0 ; rigOp --intern-op-escalation-read magic-tester "$rigPendO" || rigReadRc=$?
rigAssert "a thread holding only the question and the asker's own three emoji is open, with who it waits on, and no verdict line" \
	"$rigReadRc:$( rigHas "$rigTmp/op.out" "ESCALATION: $rigPendO open" ):$( rigHas "$rigTmp/op.out" 'WAITING-ON: magic-coordinator' ):$( LC_ALL=C grep -c '^VERDICT' "$rigTmp/op.out" )" "0:yes:yes:0"
rigThreadOf 1700000000.000777 '{"ts":"1700000000.000780","user":"URIGOWNER","text":"which file is that?","thread_ts":"1700000000.000777"}'
rigOp --intern-op-escalation-read magic-tester "$rigPendO"
rigAssert "accepted sibling: a reply that names no answer is RETURNED, still open" \
	"$( rigHas "$rigTmp/op.out" "ESCALATION: $rigPendO open" ):$( rigHas "$rigTmp/op.out" 'VERDICT: RETURNED' ):$( LC_ALL=C grep -c '^WAITING-ON' "$rigTmp/op.out" )" "yes:yes:0"
## The owner allows it, and the grant cannot be written: said in the thread, once, and the request stays open.
rigThreadOf 1700000000.000777 '{"ts":"1700000000.000781","user":"URIGOWNER","text":"allow-once","thread_ts":"1700000000.000777"}'
chmod a-w "$rigWs/.local/agents/sessions/rig-tester" "$rigWs/.local/agents/sessions/rig-tester/grants"
rigOp --intern-op-escalation-read magic-tester "$rigPendO"
rigOp --intern-op-escalation-read magic-tester "$rigPendO"
## Read while the store still cannot be written: a check of the call reads the ask once more, and applies nothing.
rigNoGrant="$( rigGrantRead magic-tester rig-tester Write "$rigWs/ELSE/o.txt" )"
chmod u+w "$rigWs/.local/agents/sessions/rig-tester" "$rigWs/.local/agents/sessions/rig-tester/grants"
rigAssert "an allow whose grant cannot be written: the thread is told it was not applied and nothing is granted, once for three reads, and the request stays open" \
	"$( rigSaid 'Read: `allow-once` by human-owner, and it could not be applied: nothing is granted, and the question stays open. The grant could not be written.' '"thread_ts":"1700000000.000777"' ):$( rigField "$rigWs/.local/agents/pending/$rigPendO.md" status ):$rigNoGrant" "1:reply-pending:"
rigOp --intern-op-escalation-read magic-tester "$rigPendO"
rigAssert "accepted sibling: with the store writable the same answer is applied, and confirmed with what is granted, to whom and how far" \
	"$( rigHas "$rigTmp/op.out" "ESCALATION: $rigPendO answered" ):$( rigSaid "Read: \`allow-once\` by human-owner. Granted: Write on $rigWs/ELSE/o.txt to magic-tester, for this one call." '"thread_ts":"1700000000.000777"' )" "yes:1"
rigSetPosts="$( rigCalls chat.postMessage )"
rigOp --intern-op-escalation-read magic-tester "$rigPendO"
rigAssert "and a second read confirms nothing again"      "$(( $( rigCalls chat.postMessage ) - rigSetPosts ))" 0

echo "-- who a task set is for, a list of tools in one entry, and a holder that is not running --"
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord
rigOp --request-permission-set --team-member magic-coordinator dispatch-rig-set --entry "Read:$rigWs/SETW/**" --scope task --session-id rig-set
rigAssert "a task set with nobody named is for the members of that task, not for the session's participants" "$( LC_ALL=C sed -n 's/^PARTICIPANTS: //p' "$rigTmp/op.out" )" "magic-developer"
rigOp --request-permission-set --team-member magic-coordinator dispatch-rig-set --entry "Read:$rigWs/SETX/**" --scope task --session-id rig-set --participant magic-tester
rigAssert "a task set that names its members is for those only" "$( LC_ALL=C sed -n 's/^PARTICIPANTS: //p' "$rigTmp/op.out" )" "magic-tester"
rigOp --request-permission-set --team-member magic-coordinator dispatch-rig-set --entry "Read:$rigWs/SETY/**" --scope session --session-id rig-set
rigAssert "accepted sibling: a session set is for everyone in the session" "$( LC_ALL=C sed -n 's/^PARTICIPANTS: //p' "$rigTmp/op.out" | LC_ALL=C tr ' ' '\n' | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )" "magic-coordinator magic-developer magic-tester "
rigOp --request-permission-set --team-member magic-coordinator dispatch-rig-set --entry "Write,Read,Glob:$rigWs/SETZ/**" --scope task --session-id rig-set --participant magic-tester
rigSetIdZ="$( LC_ALL=C sed -n 's/^PERMISSION-SET: asked //p' "$rigTmp/op.out" )"
rigAssert "one entry naming three tools for one target is three entries on the record, one a tool" \
	"$( LC_ALL=C grep '^entry: ' "$rigWs/.local/agents/pending/$rigSetIdZ.set" 2>/dev/null | LC_ALL=C tr '\n' '|' )" "entry: Write:$rigWs/SETZ/**|entry: Read:$rigWs/SETZ/**|entry: Glob:$rigWs/SETZ/**|"
rigSetPosts="$( rigCalls chat.postMessage )" ; rigSetRc=0
rigOp --request-permission-set --team-member magic-coordinator dispatch-rig-set --entry "Read,Everything:$rigWs/SETZ2/**" --scope task --session-id rig-set --participant magic-tester || rigSetRc=$?
rigAssert "a list naming a tool the permission model does not know is a correction, never a refusal: nothing is asked, and no word means every tool" \
	"$rigSetRc:$( LC_ALL=C grep -c "^CORRECTION: .*nothing was asked. The entry 'Read,Everything:$rigWs/SETZ2/\*\*' names a tool the permission model does not know: 'Everything'" "$rigTmp/op.err" ):$( LC_ALL=C grep -c -i -e 'refused' -e 'denied' "$rigTmp/op.err" ):$(( $( rigCalls chat.postMessage ) - rigSetPosts )):$( LC_ALL=C grep -c '^PERMISSION-SET: ' "$rigTmp/op.out" )" "6:1:0:0:0"
rigSetPosts="$( rigCalls chat.postMessage )"
## The team scratch is every member's floor (section (a) above), so every participant holds a write there.
rigOp --request-permission-set --team-member magic-coordinator dispatch-rig-set --entry "Write:$rigWs/.local/temp/team/held-all.txt" --scope task --session-id rig-set "${rigSetThree[@]}"
rigAssert "an entry every participant already holds is left out: said held for all, nothing asked, nothing posted" \
	"$( rigHas "$rigTmp/op.out" "HELD: Write:$rigWs/.local/temp/team/held-all.txt by every participant already" ):$( rigHas "$rigTmp/op.out" 'PERMISSION-SET: held -- every participant holds every entry already' ):$(( $( rigCalls chat.postMessage ) - rigSetPosts ))" "yes:yes:0"
rigOp --request-permission-set --team-member magic-coordinator dispatch-rig-set --entry "Edit:$rigWs/DEV/held2/**" --scope task --session-id rig-set "${rigSetThree[@]}"
rigAssert "control: an entry a participant with a live run holds is held, and nothing is asked" \
	"$( rigHas "$rigTmp/op.out" "HELD: Edit:$rigWs/DEV/held2/** by magic-developer standing" ):$( rigHas "$rigTmp/op.out" 'PERMISSION-SET: held' )" "yes:yes"
rigDead rig-set-dev
rigSetPosts="$( rigCalls chat.postMessage )"
rigOp --request-permission-set --team-member magic-coordinator dispatch-rig-set --entry "Edit:$rigWs/DEV/held3/**" --scope task --session-id rig-set "${rigSetThree[@]}"
rigAssert "an entry only a member that is not running holds is asked for, never said held with no live holder" \
	"$( rigHas "$rigTmp/op.out" "EXTRA: Edit:$rigWs/DEV/held3/**" ):$( LC_ALL=C grep -c -e '^HELD: ' -e '^PERMISSION-SET: held' "$rigTmp/op.out" ):$( LC_ALL=C grep -c '^PERMISSION-SET: asked ' "$rigTmp/op.out" ):$(( $( rigCalls chat.postMessage ) - rigSetPosts ))" "yes:0:1:1"
RIG_OP_AGENT="" RIG_OP_SESSION=""

echo "-- a participant named on a permission set may wait on its answer, though another session asked --"
rigSetThread "$rigSetIdZ" ""
RIG_OP_AGENT=magic-tester RIG_OP_SESSION=rig-set-tester rigOp --intern-op-wait-for-input magic-tester --wait-session-id rig-set-tester --wait-source "ask:$rigSetIdZ" --wait-timeout 0
rigAssert "a participant of the set waits on it: read, with the bot that posted it, and nothing there yet" \
	"$( LC_ALL=C grep -c 'may not wait on it' "$rigTmp/op.err" ):$( LC_ALL=C grep -c -x 'WAIT-RESULT: TIMEOUT' "$rigTmp/op.out" ):$( LC_ALL=C grep -c '^WAIT-NEVER-READ' "$rigTmp/op.out" )" "0:1:0"
RIG_OP_AGENT=magic-developer RIG_OP_SESSION=rig-else-dev rigOp --intern-op-wait-for-input magic-developer --wait-session-id rig-else-dev --wait-source "ask:$rigSetIdZ" --wait-timeout 0
rigAssert "accepted sibling: a run of another session, which the set does not name, may not" "$( LC_ALL=C grep -c "is a question asked by session rig-set, not rig-else-dev, so this session may not wait on it" "$rigTmp/op.err" )" 1
RIG_OP_AGENT="" RIG_OP_SESSION=""

echo "-- a call about to be refused first takes an answer that is already there on an open ask --"
rigReadRc=0 ; rigOp --intern-op-permission-grant-read magic-tester --session-id rig-set-tester --tool Read --target "$rigWs/SETZ/a.txt" || rigReadRc=$?
rigAssert "an open set that would allow the call, not answered yet: no grant, and the ask is named with who it waits on" \
	"$rigReadRc:$( LC_ALL=C grep -c '^GRANT: ' "$rigTmp/op.out" ):$( LC_ALL=C grep -c -x -F "OPEN-ASK: $rigSetIdZ permission-set human-owner" "$rigTmp/op.out" )" "1:0:1"
rigReadRc=0 ; rigOp --intern-op-permission-grant-read magic-tester --session-id rig-set-tester --tool Read --target "$rigWs/ELSE/never-asked.txt" || rigReadRc=$?
rigAssert "accepted sibling: a call no open ask covers names none" "$rigReadRc:$( LC_ALL=C grep -c '^OPEN-ASK' "$rigTmp/op.out" )" "1:0"
## An open set that asks only Edit of a folder would allow a read there too, as its grant will
## (AgentsToolsGrantsToolCovers), so it is named for one; never the other way.
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord rigOp --request-permission-set --team-member magic-coordinator dispatch-rig-set --entry "Edit:$rigWs/SETE/**" --entry "Read:$rigWs/SETR/**" --scope task --session-id rig-set --participant magic-tester
rigSetIdE="$( LC_ALL=C sed -n 's/^PERMISSION-SET: asked //p' "$rigTmp/op.out" )"
[ -n "$rigSetIdE" ] || rigRefuse "the rig's permission set request asked nothing: $( head -2 "$rigTmp/op.err" )"
rigSetThread "$rigSetIdE" ""
rigSetCovers=""
for rigSetTool in Read Grep Glob ; do
	rigReadRc=0 ; rigOp --intern-op-permission-grant-read magic-tester --session-id rig-set-tester --tool "$rigSetTool" --target "$rigWs/SETE/a.txt" || rigReadRc=$?
	rigSetCovers="$rigSetCovers$rigSetTool=$rigReadRc:$( LC_ALL=C grep -c '^GRANT: ' "$rigTmp/op.out" ):$( LC_ALL=C grep -c -x -F "OPEN-ASK: $rigSetIdE permission-set human-owner" "$rigTmp/op.out" ) "
done
rigAssert "an open set that asks only Edit of a folder is named for a Read, a Grep and a Glob there: it would allow them" "$rigSetCovers" "Read=1:0:1 Grep=1:0:1 Glob=1:0:1 "
rigReadRc=0 ; rigOp --intern-op-permission-grant-read magic-tester --session-id rig-set-tester --tool Write --target "$rigWs/SETR/a.txt" || rigReadRc=$?
rigAssert "never the other way: its entry that asks only Read of a folder names no ask for a Write there" "$rigReadRc:$( LC_ALL=C grep -c '^OPEN-ASK' "$rigTmp/op.out" )" "1:0"
rigReadRc=0 ; rigOp --intern-op-permission-grant-read magic-tester --session-id rig-set-tester --tool Edit --target "$rigWs/SETE/a.txt" || rigReadRc=$?
rigAssert "accepted sibling: the Edit it asks is named for an Edit there, as before" "$rigReadRc:$( LC_ALL=C grep -c -x -F "OPEN-ASK: $rigSetIdE permission-set human-owner" "$rigTmp/op.out" )" "1:1"
rigSetThread "$rigSetIdZ" "$( rigSetClick unlock '"URIGOWNER"' )"
rigAssert "the owner's click is there and nobody has read it: the check of the call applies it, and the call goes through" \
	"$( rigGrantRead magic-tester rig-set-tester Read "$rigWs/SETZ/a.txt" ):$( rigField "$rigWs/.local/agents/pending/$rigSetIdZ.md" status ):$( rigField "$rigWs/.local/agents/pending/$rigSetIdZ.md" verdict )" "task:reply-received:allow-set"
rigAssert "and a member the set does not name is let through by none of it" "$( rigGrantRead magic-developer rig-set-dev Read "$rigWs/SETZ/a.txt" )" ""

echo "-- who a permission question goes to, settled when it is asked --"
rigRoute(){ ## asking member, session, refusal id, who was named -> who it goes to; the whole answer stays in op.out
	RIG_OP_AGENT="" RIG_OP_SESSION="" rigOp --intern-op-permission-route "$1" --session-id "$2" --refusal-id "$3" --address-to "$4"
	LC_ALL=C sed -n 's/^ROUTE: //p' "$rigTmp/op.out"
}
## The two refused calls first, each recorded (and tracked) before anything is counted.
printf 'magic-coordinator:ws:workspace:Edit(/%s/COORD/**)\n' "$rigWs" >> "$rigWs/.local/agents/permissions.registry"
mkdir -p "$rigWs/COORD"
rigIdRt="$( rigRefusal magic-tester rig-tester Write "$rigWs/DEV/route.txt" )"
rigIdRc="$( rigRefusal magic-tester rig-tester Write "$rigWs/COORD/c.txt" )"
rigRoutePosts="$( rigCalls chat.postMessage )"
rigAssert "the coordinator named, who does not hold it: it goes to the holder running in this session, and why is said" \
	"$( rigRoute magic-tester rig-tester "$rigIdRt" magic-coordinator ):$( rigHas "$rigTmp/op.out" "ROUTE-REASON: magic-coordinator does not hold Write $rigWs/DEV/route.txt, and magic-developer holds it and runs in this session" )" "magic-developer:yes"
rigAssert "accepted sibling: the holder named, running: it stays with who was named, no reason given" \
	"$( rigRoute magic-tester rig-tester "$rigIdRt" magic-developer ):$( LC_ALL=C grep -c '^ROUTE-REASON' "$rigTmp/op.out" )" "magic-developer:0"
rigDead rig-dev
rigAssert "the holder named, with no live run in this session: it goes to the human-owner, and why is said" \
	"$( rigRoute magic-tester rig-tester "$rigIdRt" magic-developer ):$( rigHas "$rigTmp/op.out" 'ROUTE-REASON: magic-developer has no live run in this session, and nobody running in this session holds it' )" "human-owner:yes"
rigAssert "the coordinator named, the only holder not running: the human-owner, never the member who is not there" \
	"$( rigRoute magic-tester rig-tester "$rigIdRt" magic-coordinator )" "human-owner"
## The holder's run is gone, and another participant's command line still holds its spawn id:
## inside the path of a folder, and quoted in its brief after the very words a launcher uses.
## A run is its own --session-id or --resume word alone (AgentsToolsRunningSpawns), so
## that line is the other participant's run and none of the holder's.
printf '900777 claude --add-dir %s/.local/agents/spawned/rig-dev/input --session-id rig-tester --agent magic-tester Readable %s/.local/agents/spawned/rig-dev/input, as said by --session-id rig-dev\n' "$rigWs" "$rigWs" >> "$RIG_PS_LIST"
rigHelperScript AgentsTools.InternOpPermission.include AgentsToolsPermissionSessionRunning rig-tester | rigOp --intern-mcp-execute
rigAssert "a spawn id standing inside a path, or quoted in a brief, of another participant's command line is no run of its spawn: that participant runs, the holder does not" \
	"$( LC_ALL=C sort "$rigTmp/op.out" | LC_ALL=C tr '\n' '|' )" "magic-tester|"
rigAssert "so the holder whose run is gone is not chosen: the question goes on to the human-owner" \
	"$( rigRoute magic-tester rig-tester "$rigIdRt" magic-coordinator ):$( rigHas "$rigTmp/op.out" "ROUTE-REASON: magic-coordinator does not hold Write $rigWs/DEV/route.txt, and nobody running in this session holds it" )" "human-owner:yes"
rigDead rig-dev
## The same member running in another coworking session only: a run there is not told in this
## session's thread and answers nothing here, so it is no holder running in this session.
mkdir -p "$rigWs/.local/agents/spawned/rig-other"
printf -- '---\nsession-id: rig-other\nspawn-id: rig-other-dev\nhost: %s\nowner: magic-developer\nstatus: spawn-started\n---\n\n# Spawn session\n' \
	"$rigHost" > "$rigWs/.local/agents/spawned/rig-other/rig-other-dev.spawn.md"
rigLive rig-other-dev
rigHelperScript AgentsTools.InternOpPermission.include AgentsToolsPermissionSessionRunning rig-other-dev | rigOp --intern-mcp-execute
rigAssert "control: the holder's run in another coworking session is live, and is counted there" "$( LC_ALL=C tr '\n' '|' < "$rigTmp/op.out" )" "magic-developer|"
rigHelperScript AgentsTools.InternOpPermission.include AgentsToolsPermissionSessionRunning rig-tester | rigOp --intern-mcp-execute
rigAssert "a run in another coworking session is no run in this one" "$( LC_ALL=C grep -c -x -F 'magic-developer' "$rigTmp/op.out" )" 0
rigAssert "the holder running in another coworking session only is not chosen: the question goes on to the human-owner, and why is said" \
	"$( rigRoute magic-tester rig-tester "$rigIdRt" magic-coordinator ):$( rigHas "$rigTmp/op.out" "ROUTE-REASON: magic-coordinator does not hold Write $rigWs/DEV/route.txt, and nobody running in this session holds it" )" "human-owner:yes"
rigAssert "nor when it is the one named: it has no live run in this session" \
	"$( rigRoute magic-tester rig-tester "$rigIdRt" magic-developer ):$( rigHas "$rigTmp/op.out" 'ROUTE-REASON: magic-developer has no live run in this session, and nobody running in this session holds it' )" "human-owner:yes"
rigDead rig-other-dev
rigLive rig-dev
rigAssert "the human-owner named stays the human-owner"     "$( rigRoute magic-tester rig-tester "$rigIdRt" human-owner ):$( LC_ALL=C grep -c '^ROUTE-REASON' "$rigTmp/op.out" )" "human-owner:0"
rigAssert "the coordinator named, who holds it: it stays, though its own session is no spawn of this one" \
	"$( rigRoute magic-tester rig-tester "$rigIdRc" magic-coordinator ):$( LC_ALL=C grep -c '^ROUTE-REASON' "$rigTmp/op.out" )" "magic-coordinator:0"
rigAssert "deciding who it goes to posts nothing"           "$(( $( rigCalls chat.postMessage ) - rigRoutePosts ))" 0

echo "-- a member's own set does not ask again for what is held (S11.4) --"
## What the asking member holds already is granted, nothing asked, nothing edited; what a running participant holds is named and the
## member is told to ask that participant, until the explicit escalate parameter says the member needs it for itself.
printf 'magic-tester:ws:workspace:Edit(/%s/OWN/**)\n' "$rigWs" >> "$rigWs/.local/agents/permissions.registry"
rigIdOwn="$( rigRefusal magic-tester rig-tester Write "$rigWs/OWN/a.txt" )"
RIG_OP_AGENT=magic-tester RIG_OP_SESSION=rig-tester
rigSetAskPosts="$( rigCalls chat.postMessage )"
rigSetAskSets="$( ls "$rigWs/.local/agents/pending"/*.set 2> /dev/null | LC_ALL=C awk 'END { print NR + 0 ; }' )"
rigOpRc=0
rigOp --intern-op-permission-set-ask magic-tester --session-id rig-tester --refusal-id "$rigIdOwn" --task-ref "the rig" --reason "rig" --entry "Write:$rigWs/OWN/a.txt" || rigOpRc=$?
rigAssert "an entry the asker holds already: held, rc 0, nothing posted, no record, no grant written" \
	"$rigOpRc:$( LC_ALL=C grep -c '^PERMISSION-SET: held' "$rigTmp/op.out" ):$(( $( rigCalls chat.postMessage ) - rigSetAskPosts )):$(( $( ls "$rigWs/.local/agents/pending"/*.set 2> /dev/null | LC_ALL=C awk 'END { print NR + 0 ; }' ) - rigSetAskSets )):$( LC_ALL=C grep -c -F -- "$rigIdOwn" "$rigWs/.local/agents/sessions/rig-tester/grants" 2> /dev/null || : )" "0:1:0:0:0"
## One entry the asker's standing row covers and one nobody holds: the first is said held and left out of
## the ask, and is never shown in the post as an access a holder passes on.
rigLive rig-tester
rigIdMix="$( rigRefusal magic-tester rig-tester Read "$rigWs/ELSE/mix.txt" )"
rigOpRc=0
rigOp --intern-op-permission-set-ask magic-tester --session-id rig-tester --refusal-id "$rigIdMix" --task-ref "the rig" --reason "rig" --entry "Read:$rigWs/OWN/held.txt" --entry "Read:$rigWs/ELSE/mix.txt" || rigOpRc=$?
rigSetIdMix="$( LC_ALL=C sed -n 's/^PERMISSION-SET: asked //p' "$rigTmp/op.out" )"
rigAssert "an own set says held the entry it holds and asks the other one, on the record too" \
	"$rigOpRc:$( rigHas "$rigTmp/op.out" "HELD: Read:$rigWs/OWN/held.txt by magic-tester already (standing)" ):$( LC_ALL=C grep -c '^EXTRA: ' "$rigTmp/op.out" ):$( LC_ALL=C grep -c '^entry: ' "$rigWs/.local/agents/pending/$rigSetIdMix.set" 2> /dev/null )" "0:yes:1:1"
rigAssert "and the post asks that one only: the asker's own grant is never shown as held and passed on by a holder" \
	"$( rigSetBody "$rigSetIdMix" | LC_ALL=C grep -c -e 'Already held' -e 'OWN/held.txt' ):$( rigSetBody "$rigSetIdMix" | LC_ALL=C grep -c -F 'ELSE/mix.txt' )" "0:1"
rigDead rig-tester
## Every entry the floor covers: nothing is asked, and the member is told what to call next.
rigIdFloor="$( rigRefusal magic-tester rig-tester Read "$rigWs/.local/temp/team/floor.txt" )"
rigSetAskPosts="$( rigCalls chat.postMessage )"
rigOpRc=0
rigOp --intern-op-permission-set-ask magic-tester --session-id rig-tester --refusal-id "$rigIdFloor" --task-ref "the rig" --reason "rig" --entry "Read:$rigWs/.local/temp/team/floor.txt" || rigOpRc=$?
rigAssert "an own set the floor covers whole: held, rc 0, nothing posted, and the member told to make the call again" \
	"$rigOpRc:$( LC_ALL=C grep -c '^PERMISSION-SET: held' "$rigTmp/op.out" ):$( rigHas "$rigTmp/op.out" 'Make the call again' ):$(( $( rigCalls chat.postMessage ) - rigSetAskPosts ))" "0:1:yes:0"
rigIdDev="$( rigRefusal magic-tester rig-tester Write "$rigWs/DEV/setask.txt" )"
rigSetAskPosts="$( rigCalls chat.postMessage )"
rigOpRc=0
rigOp --intern-op-permission-set-ask magic-tester --session-id rig-tester --refusal-id "$rigIdDev" --task-ref "the rig" --reason "rig" --entry "Write:$rigWs/DEV/setask.txt" || rigOpRc=$?
rigAssert "an entry a running participant holds: a correction naming that participant, rc 6, nothing posted" \
	"$rigOpRc:$( rigHas "$rigTmp/op.err" 'CORRECTION: ' ):$( rigHas "$rigTmp/op.err" 'held by magic-developer' ):$(( $( rigCalls chat.postMessage ) - rigSetAskPosts ))" "6:yes:yes:0"
rigOpRc=0
rigOp --intern-op-permission-set-ask magic-tester --session-id rig-tester --refusal-id "$rigIdDev" --task-ref "the rig" --reason "rig" --entry "Write:$rigWs/DEV/setask.txt" || rigOpRc=$?
rigAssert "the same request sent again is no override: the same correction, rc 6, nothing posted" \
	"$( [ "$rigOpRc" = 6 ] && printf corrected || printf asked ):$( rigHas "$rigTmp/op.err" 'held by magic-developer' ):$(( $( rigCalls chat.postMessage ) - rigSetAskPosts ))" "corrected:yes:0"
rigAssert "and the correction names the explicit parameter" "$( rigHas "$rigTmp/op.err" 'escalate true' )" yes
rigOpRc=0
rigOp --intern-op-permission-set-ask magic-tester --session-id rig-tester --refusal-id "$rigIdDev" --task-ref "the rig" --reason "rig" --entry "Write:$rigWs/DEV/setask.txt" --escalate || rigOpRc=$?
rigAssert "with the explicit escalate option it is asked as it stands: no correction for it" \
	"$( [ "$rigOpRc" = 6 ] && printf corrected || printf asked ):$( rigHas "$rigTmp/op.err" 'held by magic-developer' )" "asked:no"
## A session or task set honours the explicit parameter the same way: an entry a running
## participant holds is held and not asked, until `--escalate` says the asker needs it itself.
rigSetEscPosts="$( rigCalls chat.postMessage )"
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord rigOp --request-permission-set --team-member magic-coordinator task-rig \
	--entry "Write:$rigWs/DEV/setask.txt" --scope session --session-id rig-cow --participant magic-developer
rigAssert "a session set does not ask for what a running participant holds: held, nothing posted" \
	"$( LC_ALL=C grep -c '^HELD: ' "$rigTmp/op.out" ):$( LC_ALL=C grep -c '^PERMISSION-SET: held' "$rigTmp/op.out" ):$(( $( rigCalls chat.postMessage ) - rigSetEscPosts ))" "1:1:0"
RIG_OP_AGENT=magic-coordinator RIG_OP_SESSION=rig-coord rigOp --request-permission-set --team-member magic-coordinator task-rig \
	--entry "Write:$rigWs/DEV/setask.txt" --scope session --session-id rig-cow --participant magic-developer --escalate
rigAssert "with escalate the same entry is asked as it stands, and named as escalated" \
	"$( LC_ALL=C grep -c '^ESCALATED: ' "$rigTmp/op.out" ):$( LC_ALL=C grep -c '^PERMISSION-SET: asked ' "$rigTmp/op.out" ):$( LC_ALL=C grep -c '^EXTRA: ' "$rigTmp/op.out" )" "1:1:1"
RIG_OP_AGENT="" RIG_OP_SESSION=""

echo "-- an agent-less parent is no live run of its owner --"
rigSpawnRecord rig-al-parent magic-architect ""
printf 'agent-less: true\n' | LC_ALL=C awk 'NR == FNR { add = $0 ; next ; } FNR > 1 && $0 == "---" && ! done { print add ; done = 1 ; } { print ; }' - "$rigWs/.local/agents/spawned/rig-cow/rig-al-parent.spawn.md" > "$rigTmp/al.md" && mv "$rigTmp/al.md" "$rigWs/.local/agents/spawned/rig-cow/rig-al-parent.spawn.md"
rigLive rig-al-parent
rigHelperScript AgentsTools.InternOpPermission.include AgentsToolsPermissionSessionRunning rig-cow | rigOp --intern-mcp-execute
rigAssert "the session's running members leave out the owner of an agent-less parent" "$( LC_ALL=C grep -c -x magic-architect "$rigTmp/op.out" ) $( LC_ALL=C grep -c -x magic-developer "$rigTmp/op.out" )" "0 1"
rigSpawnRecord rig-al-parent magic-architect ""
rigHelperScript AgentsTools.InternOpPermission.include AgentsToolsPermissionSessionRunning rig-cow | rigOp --intern-mcp-execute
rigAssert "control: the same record with no agent-less mark is a running member" "$( LC_ALL=C grep -c -x magic-architect "$rigTmp/op.out" )" "1"
rigDead rig-al-parent ; rm -f "$rigWs/.local/agents/spawned/rig-cow/rig-al-parent.spawn.md"

rigAssert "no request left this box"                       "$( LC_ALL=C awk '/^url:/ { hitCount++ ; } END { print hitCount + 0 ; }' "$RIG_CURL_LOG" )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PERMISSION HOLDS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PERMISSION_HOLDS: OK (%d assertions, offline)\n' "$rigPassCount"
