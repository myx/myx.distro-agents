#!/usr/bin/env bash
## Edges of the refusal and escalation records beside AgentsHarnessPermissionCheck: the
## session's first event-track thread opened once under concurrent refusals, malformed
## planned allows reported once and never admitting, a backtick in a target kept out of
## the post's fence, an answer pinned to one session, and one answer applied when two
## race, the coordinator's answers given with --answer-escalation from its own session,
## and none from another member's. Offline: a Slack-shaped fake curl, first on PATH, answers
## every request.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigTools="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigMember="magic-tester"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "harness not found at the origin this workspace resolves: $rigHarness"
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to record under"

## A process this rig starts and signals later is noted with when it began, and is signalled only while its pid is still that process.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package: sh-test/check-fixtures/rig-processes.include.sh"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessEscalationEdgeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2>/dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/home"
cp "$rigTest/check-fixtures/harness-escalation-edge.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

rigScenarioDir=""
RIG_DATA_ROOT=""
rigStart(){ ## scenario directory name, event-track configured (yes|no)
	rigScenarioDir="$rigTmp/$1"
	mkdir -p "$rigScenarioDir/ws/.local/.agents" "$rigScenarioDir/ws/IN" "$rigScenarioDir/ws/OUT" "$rigScenarioDir/home"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	[ "$2" != "yes" ] || printf 'SLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	## The addresses a refusal's post and an ask both need: without them the send names nowhere and
	## nothing is posted, so the rig would measure its own missing settings rather than the product.
	printf 'SLACK_CHANNEL_HUMAN_OWNER=CRIGHUMAN\n' >> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	## A home of the rig's own: the machine-wide grant set is every workspace's registry through
	## $HOME/.agents/magic-team, so under the real home the rows below are not what decides, and
	## the real ones deny magic-coordinator writes here -- an answer would be rerouted, never applied.
	## No approving what you don't hold: the answering coordinator holds the rig workspace by a standing row.
	mkdir -p "$rigScenarioDir/ws/.local/agents"
	printf 'magic-coordinator:ws:workspace:Edit(/%s/**)\n' "$rigScenarioDir/ws" > "$rigScenarioDir/ws/.local/agents/permissions.registry"
	RIG_CURL_LOG="$rigScenarioDir/curl.log"
	export RIG_CURL_LOG
	: > "$RIG_CURL_LOG"
}
## One served tool call; its output lands in the file named last.
rigTool(){ ## session id, tool, argument object, output file
	( cd "$rigScenarioDir/ws" && printf '%s' "$3" | env -u MDAT_DATA_ROOT -u MDAT_SESSION_UNATTENDED -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID \
		HOME="$rigScenarioDir/home" \
		MDAT_SPAWN_SESSION_ID="$1" ${RIG_DATA_ROOT:+MDAT_DATA_ROOT="$RIG_DATA_ROOT"} RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" MDAT_SPAWN_AGENT="$rigMember" \
		bash "$rigHarness" --intern-tool "$2" --access-read-root "$rigScenarioDir/ws" --access-write-root "$rigScenarioDir/ws/IN" ) \
		> "$4" 2> "$4.err"
}
rigRefusalId(){ ## output file
	LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$1" | sed -n 1p
}
## THE TWO WAYS A TRACKING POST LEAVES (AgentsTools.InternOpEventTrackPost.include): a root post, whose ts opens the session's thread, is
## sent to Slack and waited for; a post into a thread is queued in that thread's comms-cache outbox, one line a post, for the comms loop
## to push. The rig runs no comms loop, so a reply is read where it is queued.
rigOutboxLines(){
	cat "$rigScenarioDir"/ws/.local/cache/comms/slack/*/outbox.messages.txt 2> /dev/null || :
}
rigAllPosts(){ ## -> how many posts left, either way
	printf '%s' "$(( $( LC_ALL=C grep -c '^chat.postMessage$' "$RIG_CURL_LOG" ) + $( rigOutboxLines | LC_ALL=C grep -c 'chat.postMessage' ) ))"
}
## How many times posts, sent or queued, carry a text. The outbox packs the records queued behind one into a single message
## (AgentsTools.EventTrackSend.include), so one message can carry several reports: they are counted where they stand, not by message.
rigPostsWith(){ ## fixed text
	local postCount=0 postFile
	for postFile in "$rigScenarioDir"/post.[0-9]* ; do
		[ -f "$postFile" ] || continue
		postCount=$(( postCount + $( LC_ALL=C grep -o -F -- "$1" "$postFile" | LC_ALL=C wc -l ) ))
	done
	postCount=$(( postCount + $( rigOutboxLines | LC_ALL=C grep -o -F -- "$1" | LC_ALL=C wc -l ) ))
	printf '%s' "$postCount"
}
rigTopLevelPosts(){
	local postCount=0 postFile
	for postFile in "$rigScenarioDir"/post.[0-9]* ; do
		[ -f "$postFile" ] || continue
		LC_ALL=C grep -q -F '"thread_ts"' "$postFile" || postCount=$(( postCount + 1 ))
	done
	printf '%s' "$postCount"
}
## Acting as RIG_OP_AGENT: magic-coordinator, the member these answers come from, unless set.
rigOp(){ ## caller session (may be empty), output file, operation and its arguments
	local opSession="$1" opOut="$2" ; shift 2
	( cd "$rigScenarioDir/ws" && env -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT ${opSession:+MDAT_SPAWN_SESSION_ID="$opSession"} \
		HOME="$rigScenarioDir/home" \
		MDAT_SPAWN_AGENT="${RIG_OP_AGENT:-magic-coordinator}" MMDAPP="$rigScenarioDir/ws" RIG_SCENARIO="$rigScenarioDir" bash "$rigTools" "$@" ) > "$opOut" 2> "$opOut.err"
}

echo "-- two first refusals at once open one event-track thread --"
## The first post is answered a second late, so a thread opened outside the lock opens twice every round.
for rigRound in 1 2 3 ; do
	rigStart "race-$rigRound" yes
	: > "$rigScenarioDir/post-delay-first"
	rigTool "rig-race-$rigRound" Write "{\"path\":\"$rigScenarioDir/ws/OUT/a\",\"content\":\"x\"}" "$rigScenarioDir/out.a" &
	rigTool "rig-race-$rigRound" Write "{\"path\":\"$rigScenarioDir/ws/OUT/b\",\"content\":\"x\"}" "$rigScenarioDir/out.b" &
	wait
	rigThreadFile="$rigScenarioDir/ws/.local/agents/sessions/rig-race-$rigRound/event-track.thread"
	## A tracking post goes out through the session's outbox after the tool call has returned, so the round waits for the two posts
	## and the thread record, a bounded while, before it counts them: a count taken at once reads an outbox not yet sent.
	for rigTick in $( seq 1 60 ) ; do
		[ "$( rigAllPosts )" -ge 2 ] && [ -s "$rigThreadFile" ] && break
		sleep 0.5
	done
	sleep 1
	rigAssert "round $rigRound: two posts"               "$( rigAllPosts )" 2
	rigAssert "round $rigRound: one of them opens the thread" "$( rigTopLevelPosts )" 1
	rigAssert "round $rigRound: the thread is recorded once" "$( LC_ALL=C awk 'END { print NR ; }' "$rigThreadFile" 2>/dev/null || printf none )" 1
	rigThreadTs="$( sed -n 's/^[^:]*:\([0-9.]*\)$/\1/p' "$rigThreadFile" 2>/dev/null )"
	rigAssert "round $rigRound: the other post is in that thread" "$( rigPostsWith "\"thread_ts\":\"$rigThreadTs\"" )" 1
done

echo "-- malformed planned allows are reported once and never admit --"
rigStart planned yes
:  ## the store folders are made by the write that fills them
rigOk="$rigScenarioDir/ws/OUT/ok"
rigBad="$rigScenarioDir/ws/OUT/bad"
printf -- '---\nstatus: dispatch-started\nowner: %s\nsession-id: rig-plan\naccess-control: rig-garbage,participants:allow-once:%s:magic-coordinator:20260928T2200Z,participants:allow-write:%s::20260928T2200Z,participants:allow-write:%s:%s:20260928T2200Z,participants:allow-write:%s:magic-coordinator:20260928T2200Z\n---\n\n# Dispatch\n' \
	"$rigMember" "$rigBad" "$rigBad" "$rigBad" "$rigMember" "$rigOk" | rigOwnerData="$rigScenarioDir/ws/DATA" rigOwnerBoardPut running "dispatch-rig.md"
RIG_DATA_ROOT="$rigScenarioDir/ws/DATA"
## A home of the rig's own for the planned allows: the machine-wide grants are every workspace's registry through
## $HOME/.agents/magic-team, and the real ones deny magic-coordinator writes in the workspace this rig lies in, so the signer
## would never hold what the rig's registry gives it. Kept to this section: the answers below read the members the real home names.
rigHomeKept="$HOME" ; HOME="$rigTmp/home" ; export HOME
rigTool rig-plan Write "{\"path\":\"$rigBad\",\"content\":\"x\"}" "$rigScenarioDir/out.1"
rigAssert "the malformed entries admit nothing"        "$( [ -e "$rigBad" ] && printf written || printf refused )" refused
## The first report opens the session's thread; the rest are queued into it after the call returns, one window of the outbox apart.
for rigTick in $( seq 1 80 ) ; do
	[ "$( rigPostsWith '🚫 refusal: Planned allow ignored' )" -ge 5 ] && break
	sleep 0.5
done
rigAssert "each malformed row is reported, and a row of two tools once for each" "$( rigPostsWith '🚫 refusal: Planned allow ignored' )" 5
rigAssert "three say they are no row of access-control (garbage, a verb that is not one, no signer)" "$( rigPostsWith 'it is not a row participants:' )" 3
rigAssert "two say it is self-signed (allow-write is Edit and Write)" "$( rigPostsWith "signed by the session's own member" )" 2
rigTool rig-plan Write "{\"path\":\"$rigBad\",\"content\":\"x\"}" "$rigScenarioDir/out.2"
rigAssert "the same session is not told twice"         "$( rigPostsWith '🚫 refusal: Planned allow ignored' )" 5
rigTool rig-plan Write "{\"path\":\"$rigOk\",\"content\":\"x\"}" "$rigScenarioDir/out.3"
rigAssert "control: the well-formed entry admits its call" "$( LC_ALL=C sed -n '1s/^\(OK: wrote\).*/\1/p' "$rigScenarioDir/out.3" )" "OK: wrote"
HOME="$rigHomeKept" ; export HOME
RIG_DATA_ROOT=""

echo "-- a backtick in a target stays out of the post's fence --"
rigStart backtick yes
rigTickTarget="$rigScenarioDir/ws/OUT/a\`b"
rigTool rig-tick Write "{\"path\":\"$rigTickTarget\",\"content\":\"x\"}" "$rigScenarioDir/out"
rigTickId="$( rigRefusalId "$rigScenarioDir/out" )"
## A refusal's post is made in a job of its own after the call that refused it has returned
## (AgentsTools.InternOpPermissionRefusalLog.include), so this section waits for it, a bounded
## while, as the race section does: a count taken at once reads a post not yet made.
for rigTick in $( seq 1 60 ) ; do
	[ "$( rigPostsWith "$rigTickId" )" -ge 1 ] && break
	sleep 0.5
done
rigAssert "the refusal is posted"                      "$( rigPostsWith "$rigTickId" )" 1
rigAssert "the post carries the target with U+02CB for its backtick, its code span closing right after it, and no %60" "$( rigPostsWith 'aˋb`\nmember: ' ):$( rigPostsWith 'a%60b' )" 1:0
rigAssert "and on the plain line of its reason the same target reads as written, its backtick a backtick" "$( rigPostsWith 'OUT/a`b"' )" 1
rigAssert "the stored record keeps the target as requested" \
	"$( LC_ALL=C sed -n 's/^target: //p' "$rigScenarioDir/ws/.local/agents/sessions/rig-tick/$rigTickId.md" 2>/dev/null )" "$rigTickTarget"

echo "-- an answer pinned to one session, and two answers at once --"
rigStart answers no
rigAskPid=""
## A permission escalation to the coordinator, waiting in the background until answered.
rigAsk(){ ## target path
	## Earlier asks of this scenario stay pending once stopped, so only a new record is this ask's.
	local rigBefore=" $( cd "$rigScenarioDir/ws/.local/agents/pending" 2>/dev/null && printf '%s ' *.md ) "
	rigTool rig-asker Write "{\"path\":\"$1\",\"content\":\"x\"}" "$rigScenarioDir/refused"
	set -m
	## Named per target: an identical question to the same addressee, still open from an
	## earlier stopped ask, is not asked again (ALREADY-OPEN), so each ask must differ.
	rigTool rig-asker RequestPermission "{\"to\":\"magic-team\",\"question\":\"May this task write the refused file ${1##*/}?\",\"address_to\":\"magic-coordinator\",\"refusal_id\":\"$( rigRefusalId "$rigScenarioDir/refused" )\",\"reason\":\"rig\",\"task_ref\":\"dispatch-rig\"}" "$rigScenarioDir/ask" &
	rigAskPid=$!
	set +m
	rigProcNote "$rigAskPid"
	local waitLeft=20
	rigPending=""
	while [ -z "$rigPending" ] && [ "$waitLeft" -gt 0 ] ; do
		sleep 1 ; waitLeft=$(( waitLeft - 1 ))
		for rigPendingFile in "$rigScenarioDir/ws/.local/agents/pending"/*.md "$rigScenarioDir/ws/.local/agents/pending/closed"/*.md ; do
			[ -f "$rigPendingFile" ] || continue
			case "$rigBefore" in *" ${rigPendingFile##*/} "*) continue ;; esac
			LC_ALL=C grep -q '^status: reply-pending$' "$rigPendingFile" || continue
			## Only a complete record: its header closed and its body begun.
			LC_ALL=C grep -q -x -F '# Question asked' "$rigPendingFile" || continue
			[ "$( LC_ALL=C grep -c -x -F -- '---' "$rigPendingFile" )" -ge 2 ] || continue
			rigPending="${rigPendingFile##*/}" ; rigPending="${rigPending%.md}"
		done
	done
	[ -n "$rigPending" ] || rigRefuse "no pending escalation appeared, so no answer can be tested"
}
## Grant lines naming one refusal; no grants file is none.
rigGrantCount(){ ## refusal id
	[ -f "$rigScenarioDir/ws/.local/agents/sessions/rig-asker/grants" ] || { printf 0 ; return 0 ; }
	LC_ALL=C grep -c -F -- "$1" "$rigScenarioDir/ws/.local/agents/sessions/rig-asker/grants" || :
}
rigAskStop(){
	{ rigProcGroupSignal TERM "$rigAskPid" ; sleep 1 ; rigProcGroupSignal KILL "$rigAskPid" ; wait "$rigAskPid" ; } 2>/dev/null
}
rigAsk "$rigScenarioDir/ws/OUT/p"
rigPendingFile="$rigScenarioDir/ws/.local/agents/pending/$rigPending.md"
LC_ALL=C awk 'NR == 1 { print ; print "answerer-session: rig-pinned" ; next ; } { print ; }' "$rigPendingFile" > "$rigPendingFile.new" && mv "$rigPendingFile.new" "$rigPendingFile"
rigOp rig-coordinator "$rigScenarioDir/op" --answer-escalation --team-member magic-coordinator "$rigPending" allow-once
rigAssert "an answer from another session than the pinned one is refused" "$( LC_ALL=C grep -c 'may be answered only from session rig-pinned' "$rigScenarioDir/op.err" )" 1
rigAssert "and the record stays open"                  "$( LC_ALL=C grep -c '^status: reply-pending$' "$rigPendingFile" )" 1
rigOp rig-pinned "$rigScenarioDir/op" --answer-escalation --team-member magic-coordinator "$rigPending" allow-once
rigAssert "control: the pinned session's answer is applied" "$( LC_ALL=C grep -c "^ESCALATION: $rigPending answered" "$rigScenarioDir/op" )" 1
rigAskStop

## The claim held: an answer arriving while another is mid-apply is not applied.
rigAsk "$rigScenarioDir/ws/OUT/q"
rigPendingFile="$rigScenarioDir/ws/.local/agents/pending/$rigPending.md"
mkdir "${rigPendingFile%.md}.answered"
rigOp rig-coordinator "$rigScenarioDir/op" --answer-escalation --team-member magic-coordinator "$rigPending" allow-once
rigAssert "an answer while another holds the claim is not applied" "$( LC_ALL=C grep -c "^ESCALATION: $rigPending being-answered$" "$rigScenarioDir/op" )" 1
rigAssert "and no grant is written"                    "$( rigGrantCount "$( rigRefusalId "$rigScenarioDir/refused" )" )" 0
rmdir "${rigPendingFile%.md}.answered"
rigAskStop

## The claim names its holder -- host, pid, when that process started -- and is recoverable:
## a holder that is gone is taken over and the answer applied, once; a live one is respected.
rigClaimHost="$( hostname -s 2>/dev/null || echo unknown )"
rigClaimStart(){ ## pid -> when it started, as a claim writes it
	LC_ALL=C ps -o lstart= -p "$1" 2>/dev/null | LC_ALL=C awk 'NF { $1 = $1 ; gsub( / /, "_" ) ; print ; exit ; }'
}
rigClaimSet(){ ## holder text, or empty for a claim that names none
	rigPendingFile="$rigScenarioDir/ws/.local/agents/pending/$rigPending.md"
	rigClaimDir="${rigPendingFile%.md}.answered"
	mkdir "$rigClaimDir" || rigRefuse "the rig could not make the claim it tests"
	[ -z "$1" ] || ln -s "$1" "$rigClaimDir/holder.1" || rigRefuse "the rig could not name the claim's holder"
}
rigClaimAnswer(){ ## -> "<answered lines>:<being-answered lines>:<grants for this ask>:<holders in the claim>"
	rigOp rig-coordinator "$rigScenarioDir/op" --answer-escalation --team-member magic-coordinator "$rigPending" allow-once
	printf '%s:%s:%s:%s' "$( LC_ALL=C grep -c "^ESCALATION: $rigPending answered" "$rigScenarioDir/op" )" "$( LC_ALL=C grep -c "^ESCALATION: $rigPending being-answered$" "$rigScenarioDir/op" )" \
		"$( rigGrantCount "$( rigRefusalId "$rigScenarioDir/refused" )" )" "$( ls "$rigClaimDir" 2>/dev/null | LC_ALL=C grep -c '^holder\.[0-9]*$' )"
}
## A holder that is gone: a process that ran and ended, named exactly as it was.
rigAsk "$rigScenarioDir/ws/OUT/claim-gone"
sleep 120 &
rigGonePid=$!
rigGoneHolder="$rigClaimHost:$rigGonePid:$( rigClaimStart "$rigGonePid" )"
{ kill "$rigGonePid" ; wait "$rigGonePid" ; } 2>/dev/null
rigClaimSet "$rigGoneHolder"
## Parenthesised patterns keep bash 3.2 from closing this substitution early.
rigAssert "control: the rig read that process's start before it ended" "$( case "$rigGoneHolder" in (*:*:?*) printf yes ;; (*) printf no ;; esac )" yes
rigAssert "a claim whose holder is gone is taken over: the answer is applied, one grant, a second holder beside the first" "$( rigClaimAnswer )" "1:0:1:2"
rigAssert "the takeover removed and renamed nothing: the holder that is gone is still named as it was" "$( readlink "$rigClaimDir/holder.1" 2>/dev/null )" "$rigGoneHolder"
rigAssert "and it is said, naming who was gone"        "$( LC_ALL=C grep -c -F "is taken over: $rigGoneHolder is gone" "$rigScenarioDir/op.err" )" 1
rigAssert "the answer after it finds the record answered, and applies nothing more" "$( rigClaimAnswer | cut -d: -f1-3 ):$( LC_ALL=C grep -c "$rigPending is not open, so it takes no answer" "$rigScenarioDir/op.err" )" "0:0:1:1"
rigAskStop
## A live holder is respected; once it is gone, the same answer is applied.
rigAsk "$rigScenarioDir/ws/OUT/claim-live"
sleep 120 &
rigLivePid=$!
rigProcNote "$rigLivePid"
rigClaimSet "$rigClaimHost:$rigLivePid:$( rigClaimStart "$rigLivePid" )"
rigAssert "a claim held by a live applier is not taken: nothing applied, no grant, no second holder" "$( rigClaimAnswer )" "0:1:0:1"
rigAssert "and the record stays open"                  "$( LC_ALL=C grep -c '^status: reply-pending$' "$rigPendingFile" )" 1
{ rigProcSignal TERM "$rigLivePid" ; wait "$rigLivePid" ; } 2>/dev/null
rigAssert "once that holder is gone, the answer is applied, once" "$( rigClaimAnswer )" "1:0:1:2"
rigAskStop
## The same pid started at another time is another process: its holder is gone.
rigAsk "$rigScenarioDir/ws/OUT/claim-reused"
rigClaimSet "$rigClaimHost:$$:Mon_Jan_1_00:00:00_2001"
rigAssert "a holder's pid now given to another process does not keep the claim" "$( rigClaimAnswer )" "1:0:1:2"
rigAskStop
## A holder on another host cannot be seen from here: respected, never taken.
rigAsk "$rigScenarioDir/ws/OUT/claim-far"
rigClaimSet "rig-other-host:1:Mon_Jan_1_00:00:00_2001"
rigAssert "a claim held on another host is not taken" "$( rigClaimAnswer )" "0:1:0:1"
rigAskStop
## A claim that names no holder, left long ago: the stuck claim from before holders were named.
rigAsk "$rigScenarioDir/ws/OUT/claim-old"
rigClaimSet ""
touch -t 202001010000 "$rigClaimDir"
rigAssert "a claim naming no holder, long left, is taken over and the answer applied" "$( rigClaimAnswer )" "1:0:1:1"
rigAskStop

## An apply that stopped half way is completed by the next holder of the claim, from the note
## it left there: the answer it noted and no other, its grant once, its record closed once.
## Each state is the one a process that went at that step leaves; the later ones are made
## from a whole apply, put back to that step.
rigGoneHolderNew(){ ## -> rigGoneHolder, naming a process that ran and ended
	sleep 120 &
	rigGonePid=$!
	rigGoneHolder="$rigClaimHost:$rigGonePid:$( rigClaimStart "$rigGonePid" )"
	{ kill "$rigGonePid" ; wait "$rigGonePid" ; } 2>/dev/null
}
rigRead(){ ## the read of the pending record, as its asker's wait makes it
	rigOp rig-asker "$rigScenarioDir/op" --intern-op-escalation-read "$rigMember" "$rigPending"
}
rigNoteState(){ ## -> applied | noted | none
	if [ -f "$rigClaimDir/verdict" ] ; then printf noted ; elif [ -f "$rigClaimDir/verdict.applied" ] ; then printf applied ; else printf none ; fi
}
## Stopped after the note, before the grant.
rigAsk "$rigScenarioDir/ws/OUT/crash-noted"
rigCrashRefusal="$( rigRefusalId "$rigScenarioDir/refused" )"
rigGoneHolderNew
rigClaimSet "$rigGoneHolder"
printf 'verdict: allow-once\nby: magic-coordinator\ntext: \nsession: rig-coordinator\nclosed-by: \nfloor: \n' > "$rigClaimDir/verdict"
rigRead
rigAssert "stopped after the note, before the grant: the next read completes the noted answer, with one grant" \
	"$( LC_ALL=C grep -c "^ESCALATION: $rigPending answered" "$rigScenarioDir/op" ):$( LC_ALL=C grep -c -x 'VERDICT: allow-once' "$rigScenarioDir/op" ):$( LC_ALL=C grep -c -x 'ANSWERED-BY: magic-coordinator' "$rigScenarioDir/op" ):$( rigGrantCount "$rigCrashRefusal" )" "1:1:1:1"
rigAssert "the note is marked applied, and names the stamp and the grant it wrote" \
	"$( rigNoteState ):$( LC_ALL=C grep -c -e '^grant-stamp: [0-9T]*Z$' -e "^grant: once $rigCrashRefusal\$" "$rigClaimDir/verdict.applied" 2>/dev/null )" "applied:2"
rigAskStop
## Stopped after the grant, before the close.
rigAsk "$rigScenarioDir/ws/OUT/crash-granted"
rigCrashRefusal="$( rigRefusalId "$rigScenarioDir/refused" )"
rigPendingFile="$rigScenarioDir/ws/.local/agents/pending/$rigPending.md"
rigClaimDir="${rigPendingFile%.md}.answered"
rigAtRecord(){ ## the record is in pending/ while open and in closed/ once closed (retention); the claim directory stays in pending/
	[ -f "$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" ] && rigPendingFile="$rigScenarioDir/ws/.local/agents/pending/$rigPending.md" || rigPendingFile="$rigScenarioDir/ws/.local/agents/pending/closed/$rigPending.md"
}
rigOp rig-coordinator "$rigScenarioDir/op" --answer-escalation --team-member magic-coordinator "$rigPending" allow-once
rigAssert "control: a whole apply leaves its note applied, and one grant" \
	"$( LC_ALL=C grep -c "^ESCALATION: $rigPending answered" "$rigScenarioDir/op" ):$( rigNoteState ):$( rigGrantCount "$rigCrashRefusal" )" "1:applied:1"
rigCrashPosts="$( rigPostsWith 'permission granted' )"
rigAtRecord
mv "$rigClaimDir/verdict.applied" "$rigClaimDir/verdict"
LC_ALL=C awk '$0 == "status: reply-received" && ! reopened { print "status: reply-pending" ; reopened = 1 ; next ; } { print ; }' "$rigPendingFile" > "$rigPendingFile.new" && mv "$rigPendingFile.new" "$rigPendingFile"
rigRead
rigAtRecord
rigAssert "stopped after the grant, before the close: completed and closed, with no second grant line and no second post" \
	"$( LC_ALL=C grep -c "^ESCALATION: $rigPending answered" "$rigScenarioDir/op" ):$( LC_ALL=C grep -c -x 'status: reply-received' "$rigPendingFile" ):$( rigNoteState ):$( rigGrantCount "$rigCrashRefusal" ):$(( $( rigPostsWith 'permission granted' ) - rigCrashPosts ))" "1:1:applied:1:0"
## Stopped after the close, before the rest of it was kept.
rigAtRecord
mv "$rigClaimDir/verdict.applied" "$rigClaimDir/verdict"
LC_ALL=C awk 'index( $0, "grant: " ) != 1 { print ; }' "$rigPendingFile" > "$rigPendingFile.new" && mv "$rigPendingFile.new" "$rigPendingFile"
rigRead
rigAtRecord
rigAssert "stopped after the close, before the rest: the read finishes it, the grant line back on the record, nothing granted twice" \
	"$( LC_ALL=C grep -c "^ESCALATION: $rigPending answered" "$rigScenarioDir/op" ):$( LC_ALL=C grep -c -x "GRANT: once $rigCrashRefusal" "$rigScenarioDir/op" ):$( LC_ALL=C grep -c '^grant: once ' "$rigPendingFile" ):$( rigNoteState ):$( rigGrantCount "$rigCrashRefusal" )" "1:1:1:applied:1"
rigAskStop
## Another answer that finds a stopped apply completes the noted one, and is itself not applied.
rigAsk "$rigScenarioDir/ws/OUT/crash-other"
rigCrashRefusal="$( rigRefusalId "$rigScenarioDir/refused" )"
rigGoneHolderNew
rigClaimSet "$rigGoneHolder"
printf 'verdict: allow-once\nby: magic-coordinator\ntext: \nsession: rig-coordinator\nclosed-by: \nfloor: \n' > "$rigClaimDir/verdict"
rigOp rig-coordinator "$rigScenarioDir/op" --answer-escalation --team-member magic-coordinator "$rigPending" deny
rigAtRecord
rigAssert "a deny that finds a stopped allow completes the allow that was noted, and is itself not applied" \
	"$( LC_ALL=C grep -c -x 'verdict: allow-once' "$rigPendingFile" ):$( rigGrantCount "$rigCrashRefusal" ):$( LC_ALL=C grep -c 'was answered first by magic-coordinator, with allow-once, so this answer is not applied' "$rigScenarioDir/op.err" ):$( LC_ALL=C grep -c "the answer deny for $rigPending was not applied" "$rigScenarioDir/op.err" )" "1:1:1:1"
rigAskStop
## An allow whose grant cannot be written is not recorded: the request stays open.
rigAsk "$rigScenarioDir/ws/OUT/no-grant"
rigCrashRefusal="$( rigRefusalId "$rigScenarioDir/refused" )"
rigPendingFile="$rigScenarioDir/ws/.local/agents/pending/$rigPending.md"
mv "$rigScenarioDir/ws/.local/agents/sessions/rig-asker/$rigCrashRefusal.md" "$rigScenarioDir/refusal.away"
rigOp rig-coordinator "$rigScenarioDir/op" --answer-escalation --team-member magic-coordinator "$rigPending" allow-once
rigAssert "an allow whose grant cannot be written is not recorded: still open, said as returned with the reason, no claim left" \
	"$( LC_ALL=C grep -c -x 'status: reply-pending' "$rigPendingFile" ):$( LC_ALL=C grep -c -x "ESCALATION: $rigPending open" "$rigScenarioDir/op" ):$( LC_ALL=C grep -c -x 'VERDICT: RETURNED' "$rigScenarioDir/op" ):$( LC_ALL=C grep -c 'but its grant could not be written' "$rigScenarioDir/op" ):$( [ -e "${rigPendingFile%.md}.answered" ] && printf claim-left || printf no-claim ):$( rigGrantCount "$rigCrashRefusal" )" "1:1:1:1:no-claim:0"
mv "$rigScenarioDir/refusal.away" "$rigScenarioDir/ws/.local/agents/sessions/rig-asker/$rigCrashRefusal.md"
rigOp rig-coordinator "$rigScenarioDir/op" --answer-escalation --team-member magic-coordinator "$rigPending" allow-once
rigAssert "and once it can be written, the same answer is applied, with one grant" "$( LC_ALL=C grep -c "^ESCALATION: $rigPending answered" "$rigScenarioDir/op" ):$( rigGrantCount "$rigCrashRefusal" )" "1:1"
rigAskStop

## Two answers at once: one applies, one grant, one reply in the thread -- the confirmation
## of the answer that was applied, and no other line -- whichever of the two is a moment
## ahead, so the race is run several times over.
for rigRaceRound in 1 2 3 4 5 ; do
	rigAsk "$rigScenarioDir/ws/OUT/r$rigRaceRound"
	rigRaceRefusal="$( rigRefusalId "$rigScenarioDir/refused" )"
	rigRaceNotes="$( rigPostsWith 'Read: `allow-once` by magic-coordinator. Granted: Write on ' )"
	rigOp rig-coordinator "$rigScenarioDir/op.x" --answer-escalation --team-member magic-coordinator "$rigPending" allow-once &
	rigAnswerX=$!
	rigOp rig-coordinator "$rigScenarioDir/op.y" --answer-escalation --team-member magic-coordinator "$rigPending" allow-once &
	rigAnswerY=$!
	wait "$rigAnswerX" "$rigAnswerY" 2>/dev/null
	rigAssert "round $rigRaceRound: of two answers at once, exactly one is applied" "$( cat "$rigScenarioDir/op.x" "$rigScenarioDir/op.y" | LC_ALL=C grep -c "^ESCALATION: $rigPending answered" )" 1
	rigAssert "round $rigRaceRound: the other one is refused, not reported as an answer" \
		"$( cat "$rigScenarioDir/op.x.err" "$rigScenarioDir/op.y.err" | LC_ALL=C grep -c -e "the answer allow-once for $rigPending was not applied" -e "$rigPending is not open, so it takes no answer" )" 1
	rigAssert "round $rigRaceRound: and exactly one grant is written" "$( rigGrantCount "$rigRaceRefusal" )" 1
	rigAssert "round $rigRaceRound: and it is said in the thread once, by the confirmation of the answer that was applied, and by no second line" \
		"$(( $( rigPostsWith 'Read: `allow-once` by magic-coordinator. Granted: Write on ' ) - rigRaceNotes )):$( rigPostsWith 'Answered by' )" "1:0"
	rigAskStop
done

## Who answers: the coordinator's own session, as itself or with its own form; never another member's.
rigAsk "$rigScenarioDir/ws/OUT/s"
rigPendingFile="$rigScenarioDir/ws/.local/agents/pending/$rigPending.md"
RIG_OP_AGENT=magic-tester rigOp rig-coordinator "$rigScenarioDir/op" --answer-escalation --team-member magic-coordinator "$rigPending" allow-once
rigAssert "another member's session cannot answer as the coordinator" "$( LC_ALL=C grep -c 'this session acts as magic-tester, so it cannot act as magic-coordinator' "$rigScenarioDir/op.err" )" 1
rigAssert "and the record stays open"                  "$( LC_ALL=C grep -c '^status: reply-pending$' "$rigPendingFile" )" 1
rigOp rig-coordinator "$rigScenarioDir/op" --answer-escalation --team-member magic-coordinator "$rigPending" allow-once
rigAssert "control: the coordinator's session answers as the addressee itself" "$( LC_ALL=C grep -c "^ESCALATION: $rigPending answered" "$rigScenarioDir/op" )" 1
rigAskStop

echo "-- only a reply's first word is an answer: one anywhere else is never taken --"
## The reader alone, over one rendered reply: "<verdict>|<author>" (its third field, the
## reply ts, is left out here).
rigVerdictOf(){ ## kind, options, reply text
	printf '1700000001.000200 | URIGOWNER | %s\n' "$3" \
		| MDAT_VERDICT_KIND="$1" MDAT_VERDICT_OPTIONS="$2" MDAT_VERDICT_AUTHORS=URIGOWNER LC_ALL=C awk -f "$rigHere/questions/AgentsEscalationVerdict.awk" | tr '\t' '|' | cut -d'|' -f1-2
}
rigDecisionOptions="- alpha the first way"$'\n'"- beta the second way"
rigAssert "control: a first-word answer is classified"   "$( rigVerdictOf permission '' 'allow-once' )" "allow-once|URIGOWNER"
rigAssert "control: a first-word answer still wins"      "$( rigVerdictOf readback '' 'YES, SURE allow' )" "yes|URIGOWNER"
rigAssert "permission: an answer after other words is not taken" "$( rigVerdictOf permission '' 'YES, SURE allow-once' )" "RETURNED|"
rigAssert "permission: an answer mid-sentence is not taken" "$( rigVerdictOf permission '' 'sure, allow-session please' )" "RETURNED|"
rigAssert "readback: an answer after other words is not taken" "$( rigVerdictOf readback '' 'sure yes' )" "RETURNED|"
rigAssert "readback: \"not correct\" is not a correction" "$( rigVerdictOf readback '' 'not correct, the host is rig-host' )" "RETURNED|"
rigAssert "decision: an option after other words is not taken" "$( rigVerdictOf decision "$rigDecisionOptions" 'I pick beta' )" "RETURNED|"
rigAssert "\"do not deny\" is not deny"                   "$( rigVerdictOf permission '' 'do not deny' )" "RETURNED|"
rigAssert "\"don't allow-session\" grants nothing"        "$( rigVerdictOf permission '' "don't allow-session" )" "RETURNED|"
rigAssert "\"not allow-once\" grants nothing"             "$( rigVerdictOf permission '' 'not allow-once' )" "RETURNED|"
rigAssert "\"allow-once please\" is no answer"            "$( rigVerdictOf permission '' 'allow-once please' )" "RETURNED|"
rigAssert "\"allow-once, please\" is allow-once"          "$( rigVerdictOf permission '' 'allow-once, please' )" "allow-once|URIGOWNER"
rigAssert "\"deny\" is deny"                              "$( rigVerdictOf permission '' 'deny' )" "deny|URIGOWNER"
rigAssert "decision: the option's first word answers"    "$( rigVerdictOf decision "$rigDecisionOptions" 'beta, the second way' )" "beta|URIGOWNER"
rigAssert "a reply naming no answer stays unclassified"  "$( rigVerdictOf permission '' 'YES, SURE allow' )" "RETURNED|"
rigAssert "a reply naming two answers stays unclassified" "$( rigVerdictOf decision "$rigDecisionOptions" 'I pick alpha or beta' )" "RETURNED|"
rigAssert "an answer inside a longer word is not named"  "$( rigVerdictOf permission '' 'reallow-once-ish' )" "RETURNED|"

echo "-- a plain affirmation: yes for a readback, the recommended option for a decision, never a permission --"
rigRecommendedOptions="- alpha the first way"$'\n'"- beta the second way (Recommended)"
rigAssert "readback: \"I confirm this Q\" is no answer"   "$( rigVerdictOf readback '' 'I confirm this Q' )" "RETURNED|"
rigAssert "readback: \"I confirm, this Q\" is yes"        "$( rigVerdictOf readback '' 'I confirm, this Q' )" "yes|URIGOWNER"
rigAssert "readback: \"Ok.\" is yes"                       "$( rigVerdictOf readback '' 'Ok.' )" "yes|URIGOWNER"
rigAssert "readback: \"I do not confirm\" is not"          "$( rigVerdictOf readback '' 'I do not confirm' )" "RETURNED|"
rigAssert "decision: \"Agreed\" takes the recommended one" "$( rigVerdictOf decision "$rigRecommendedOptions" 'Agreed, go' )" "beta|URIGOWNER"
rigAssert "decision: an option word still wins over it"   "$( rigVerdictOf decision "$rigRecommendedOptions" 'alpha' )" "alpha|URIGOWNER"
rigAssert "decision: with none marked, ok answers nothing" "$( rigVerdictOf decision "$rigDecisionOptions" 'ok' )" "RETURNED|"
rigAssert "permission: ok answers nothing"                "$( rigVerdictOf permission '' 'ok' )" "RETURNED|"
rigAssert "permission: yes answers nothing"               "$( rigVerdictOf permission '' 'yes' )" "RETURNED|"
## A member's reply starts with the send header every member message carries: it is no part
## of the reply, so the first word after it is the answer.
rigHeader=':mouse: *_magic-coordinator_* @dispatchr → <@URIGASKER>.'
rigAssert "a member's reply: the first line after its send header is the answer" "$( rigVerdictOf permission '' "$rigHeader allow-once. The owner decided." )" "allow-once|URIGOWNER"
rigAssert "the header on a line of its own, the answer on the next" "$( rigVerdictOf permission '' "$rigHeader"$'\n''deny' )" "deny|URIGOWNER"
rigAssert "a member's reply that names no answer after its header is returned" "$( rigVerdictOf permission '' "$rigHeader this is not decided yet." )" "RETURNED|"
rigAssert "a header with no mark and two addressees is a header too" "$( rigVerdictOf decision "$rigDecisionOptions" '*_keeper-myx_* @keeper → *_magic-tester_* @tester; *_magic-developer_* <@URIGDEV>. beta' )" "beta|URIGOWNER"
rigAssert "an arrow in a person's own words is no header" "$( rigVerdictOf permission '' 'see a → b. allow-once' )" "RETURNED|"
rigAssert "permission set: edit is a reply, carrying the change" "$( rigVerdictOf permission-set '' 'edit: drop the cred entry' )" "edit -- drop the cred entry|URIGOWNER"
rigAssert "permission set: a typed ok grants nothing"     "$( rigVerdictOf permission-set '' 'ok' )" "RETURNED|"
rigReactionOf(){ ## kind, options, reaction name
	printf 'reaction on the question: [reactions: %s x1 (URIGOWNER)]\n' "$3" \
		| MDAT_VERDICT_KIND="$1" MDAT_VERDICT_OPTIONS="$2" MDAT_VERDICT_AUTHORS=URIGOWNER LC_ALL=C awk -f "$rigHere/questions/AgentsEscalationVerdict.awk" | tr '\t' '|' | cut -d'|' -f1-2
}
rigAssert "decision: a +1 reaction takes the recommended one" "$( rigReactionOf decision "$rigRecommendedOptions" '+1::skin-tone-2' )" "beta|URIGOWNER"
rigAssert "readback: an ok_hand reaction is yes"          "$( rigReactionOf readback '' 'ok_hand' )" "yes|URIGOWNER"
rigAssert "permission: a +1 reaction answers nothing"     "$( rigReactionOf permission '' '+1' )" "RETURNED|"
rigAssert "permission set: the unlock click allows the set" "$( rigReactionOf permission-set '' 'unlock' )" "allow-set|URIGOWNER"
rigAssert "permission set: the cross denies"              "$( rigReactionOf permission-set '' 'x' )" "deny|URIGOWNER"
rigAssert "permission set: a thumbs up or an ok click grants nothing" "$( rigReactionOf permission-set '' '+1' ):$( rigReactionOf permission-set '' 'ok' )" "RETURNED|:RETURNED|"
rigAssert "permission set: the cross beside the unlock denies" \
	"$( printf 'reaction on the question: [reactions: unlock x1 (URIGOWNER)]\nreaction on the question: [reactions: x x1 (URIGOWNER)]\n' | MDAT_VERDICT_KIND=permission-set MDAT_VERDICT_AUTHORS=URIGOWNER LC_ALL=C awk -f "$rigHere/questions/AgentsEscalationVerdict.awk" | tr '\t' '|' | cut -d'|' -f1-2 )" "deny|URIGOWNER"
rigAssert "permission set: a click by the account that asked never counts" \
	"$( printf 'reaction on the question: [reactions: unlock x1 (URIGBOT)]\n' | MDAT_VERDICT_KIND=permission-set MDAT_VERDICT_AUTHORS='URIGOWNER URIGBOT' MDAT_VERDICT_ASKING=URIGBOT LC_ALL=C awk -f "$rigHere/questions/AgentsEscalationVerdict.awk" | tr '\t' '|' | cut -d'|' -f1-2 )" "RETURNED|"

echo "-- a reply opening with a quote of the question: its first unquoted line is the verdict --"
rigAssert "a fenced quote, then I confirm, is yes"        "$( rigVerdictOf readback '' $'```Did I read your intent right?```\nI confirm, go ahead' )" "yes|URIGOWNER"
rigAssert "a fence over several lines is skipped"         "$( rigVerdictOf readback '' $'```\nDid I read\nyour intent right?\n```\nyes' )" "yes|URIGOWNER"
rigAssert "&gt; quoted lines are skipped"                 "$( rigVerdictOf decision "$rigDecisionOptions" $'&gt; Which way?\n&gt; alpha or beta\n\nbeta' )" "beta|URIGOWNER"
rigAssert "> quoted lines are skipped"                    "$( rigVerdictOf permission '' $'> May the rig write it?\nallow-once' )" "allow-once|URIGOWNER"
rigAssert "an unquoted first line still decides alone"    "$( rigVerdictOf readback '' $'hmm\nyes' )" "RETURNED|"
rigAssert "the plain answer text skips the quote too"     "$( printf '1700000001.000200 | URIGOWNER | %s\n' $'```Did I read it?```\nkeep it, signed off\nmore' | LC_ALL=C awk -f "$rigHere/questions/AgentsPendingReplyAnswerText.awk" )" "keep it, signed off"
rigAssert "and the clarifications start after it"         "$( printf '1700000001.000200 | URIGOWNER | %s\n' $'```Did I read it?```\nkeep it, signed off\nmore' | LC_ALL=C awk -v answerTs=1700000001.000200 -f "$rigHere/questions/AgentsPendingReplyClarifications.awk" | cut -f3 )" "more"

rigAssert "no request left this box"                   "$( cat "$rigTmp"/*/curl.log | LC_ALL=C awk '/^url:/ { hitCount++ ; } END { print hitCount + 0 ; }' )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ESCALATION EDGE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'HARNESS_ESCALATION_EDGE: OK (%d assertions, offline)\n' "$rigPassCount"
