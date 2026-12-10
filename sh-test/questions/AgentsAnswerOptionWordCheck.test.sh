#!/usr/bin/env bash
## Behavioural check on how a typed answer names an option, through the answer operation
## (--answer-escalation): an option is named by its number, and by its first word with the
## punctuation that closes it removed -- a comma, a colon or a full stop alike. The reader that
## decides this is one function, AgentsEscalationVerdict.awk, which a reply is read by too, so a
## word taken on one path is taken on every path.
##
## Held as eight rows, each through the real operations:
##   A. a decision whose option reads `Branch-scoped, as my change now does it`, answered `1`:
##      applied, and the record closes with `branch-scoped`, the number naming that option.
##   B. the same record answered `Branch-scoped`: applied with `branch-scoped`.
##   C. the same record answered `Branch-scoped,`, its comma: applied with `branch-scoped`.
##   D. an option reading `Build: go on`, answered `Build`: applied with `build`.
##   E. an option reading `Hold. wait`, answered `Hold`: applied with `hold`.
##   F. the same record answered `Sail`, a word no option starts with: refused as no verdict of
##      it, the record open, nothing posted. The control on what the widening must not accept.
##   G. a question with no answer form and no options (free text), answered a whole sentence:
##      applied with that sentence as its answer.
##   H. the same free-text record answered `none`: applied with `none`.
##
## F is the control on the word reading; D is the control on the punctuation already taken
## before this check existed.
##
## Offline: a Slack-shaped fake curl is first on PATH, a ps that lists the rig's own runs only is
## beside it, and every record, thread and workspace is this check's own under its temp tree.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTools="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTools" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTools"
for rigNeed in magic-tester magic-developer magic-coordinator ; do
	[ -r "${MDAT_SKILLSET_ROOT:-}/$rigNeed/$rigNeed.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigNeed"
done

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsAnswerOptionWordCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
cp "$rigTest/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
## The rig's own process list: a spawn is found running by its spawn id in the host's process list,
## so the ps first on PATH answers the whole-host listing from the rig's own list and hands every
## other call to the real ps.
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

## The rig workspace: a session rig-cow with the coordinator, the developer and the tester. The
## developer is the one every question below is addressed to, and it runs now.
rigWs="$rigTmp/ws"
rigData="$rigWs/DATA"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned/rig-cow" "$rigWs/.local/agents/sessions/rig-cow" "$rigWs/.local/agents/pending"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'magic-developer:ws:workspace:Edit(/%s/**)\n' "$rigWs" > "$rigWs/.local/agents/permissions.registry"
rigHost="$( hostname -s 2> /dev/null || echo unknown )"
rigSpawnRecord(){ ## spawn id, owner, parent session id
	printf -- '---\nsession-id: rig-cow\nspawn-id: %s\n%shost: %s\nowner: %s\nstatus: spawn-started\n---\n\n# Spawn session\n' \
		"$1" "${3:+parent-spawn-id: $3$'\n'}" "$rigHost" "$2" > "$rigWs/.local/agents/spawned/rig-cow/$1.spawn.md"
}
rigSpawnRecord rig-coord magic-coordinator ""
rigSpawnRecord rig-dev magic-developer rig-coord
rigSpawnRecord rig-tester magic-tester rig-coord
printf '%s rig-run --session-id %s\n' "$(( 900000 + RANDOM ))" rig-dev >> "$RIG_PS_LIST"
## The session's own thread, which is not the thread any question below is asked in.
printf 'CRIG00001:1700000000.000900\n' > "$rigWs/.local/agents/sessions/rig-cow/session.thread"
RIG_CURL_LOG="$rigTmp/curl.log"
export RIG_CURL_LOG
: > "$RIG_CURL_LOG"

RIG_OP_AGENT=""
RIG_OP_SESSION=""
rigOp(){
	( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_SESSION_ID \
		${RIG_OP_SESSION:+MDAT_SPAWN_SESSION_ID="$RIG_OP_SESSION"} ${RIG_OP_AGENT:+MDAT_SPAWN_AGENT="$RIG_OP_AGENT"} \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" RIG_SCENARIO="$rigTmp" bash "$rigTools" "$@" ) > "$rigTmp/op.out" 2> "$rigTmp/op.err"
}
rigField(){ ## file, field
	LC_ALL=C awk -F': ' -v wantField="$2" '$1 == wantField { print substr( $0, length( wantField ) + 3 ) ; exit ; }' "$1" 2> /dev/null
}
## A record closed by its answer moves to pending/closed/ (retention), so both readers look in
## either store: a check that read the live folder alone would report a closed record as missing.
rigRecordFile(){ ## pending id
	if [ -f "$rigWs/.local/agents/pending/$1.md" ] ; then printf '%s' "$rigWs/.local/agents/pending/$1.md"
	else printf '%s' "$rigWs/.local/agents/pending/closed/$1.md" ; fi
}
rigStatus(){ LC_ALL=C sed -n 's/^status: //p' "$( rigRecordFile "$1" )" 2> /dev/null | LC_ALL=C head -1 ; }
rigVerdict(){ LC_ALL=C sed -n 's/^verdict: //p' "$( rigRecordFile "$1" )" 2> /dev/null | LC_ALL=C head -1 ; }
## Each question has a thread of its own, named by its number: 1700000000.0002<n>.
rigAskNo=0
rigThread=""
rigPend=""
rigAsk(){ ## addressee, kind, select (may be empty), options (may be empty) -> rigPend, rigThread
	rigAskNo=$(( rigAskNo + 1 ))
	rigThread="1700000000.0002$( printf '%02d' "$rigAskNo" )"
	rigPend="$( printf '# Ask\n\nWhich way for the rig?\n' | ( cd "$rigWs" && env -u MDAT_SPAWN_AGENT MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" RIG_SCENARIO="$rigTmp" bash "$rigTools" \
		--intern-op-pending-reply-open magic-tester --to CRIG00001 --session-id rig-tester --kind "$2" --address-to "$1" \
		${3:+--select "$3"} ${4:+--options "$4"} \
		--channel CRIG00001 --question-ts "$rigThread" --thread-ts "$rigThread" --addressees URIGOWNER --asking-accounts ' URIGSELF1 ' 2> /dev/null ) )"
	[ -n "$rigPend" ] || rigRefuse "no pending reply record could be opened"
}
## The posts made since a mark, as their numbers: the fake curl numbers each post it takes.
rigPostMark=0
rigMark(){ rigPostMark="$( cat "$rigTmp/posts" 2> /dev/null || printf 0 )" ; }
## How many of the posts made since the mark hold every text given.
rigNew(){ ## fixed text...
	local newNo newText newAll newCount=0 newLast
	newLast="$( cat "$rigTmp/posts" 2> /dev/null || printf 0 )"
	newNo="$rigPostMark"
	while [ "$newNo" -lt "$newLast" ] ; do
		newNo=$(( newNo + 1 ))
		[ -f "$rigTmp/post.$newNo" ] || continue
		newAll=1
		for newText in "$@" ; do LC_ALL=C grep -q -F -- "$newText" "$rigTmp/post.$newNo" || { newAll="" ; break ; } ; done
		[ -z "$newAll" ] || newCount=$(( newCount + 1 ))
	done
	printf '%s' "$newCount"
}
rigAnswer(){ ## answering member, its session, verdict
	rigMark
	RIG_OP_AGENT="$1" RIG_OP_SESSION="$2" rigOp --answer-escalation --team-member "$1" "$rigPend" "$3"
}

## The measured record: an option whose first word closes on a comma.
rigCommaOptions=$'Branch-scoped, as my change now does it\nMain-only, and nothing else moves'
rigComma=$'branch-scoped'

echo "-- A. an option is named by its number --"
rigAsk magic-developer decision "" "$rigCommaOptions"
rigAskA="$rigPend"
rigAnswer magic-developer rig-dev 1
rigAssert "A. the answer is applied"                       "$( rigHas "$rigTmp/op.out" "ESCALATION: $rigAskA answered" )" yes
rigAssert "A. and the number names that option's word"     "$( rigHas "$rigTmp/op.out" "VERDICT: $rigComma" )" yes
rigAssert "A. the record closes carrying that word"        "$( rigStatus "$rigAskA" ):$( rigVerdict "$rigAskA" )" "reply-received:$rigComma"

echo "-- B. an option is named by its first word, no punctuation --"
rigAsk magic-developer decision "" "$rigCommaOptions"
rigAskB="$rigPend"
rigAnswer magic-developer rig-dev Branch-scoped
rigAssert "B. the answer is applied, with that word"       "$( rigHas "$rigTmp/op.out" "VERDICT: $rigComma" )" yes
rigAssert "B. the record closes carrying that word"        "$( rigStatus "$rigAskB" ):$( rigVerdict "$rigAskB" )" "reply-received:$rigComma"

echo "-- C. an option is named by its first word with its own comma --"
rigAsk magic-developer decision "" "$rigCommaOptions"
rigAskC="$rigPend"
rigAnswer magic-developer rig-dev 'Branch-scoped,'
rigAssert "C. the answer is applied, with that word"       "$( rigHas "$rigTmp/op.out" "VERDICT: $rigComma" )" yes
rigAssert "C. the record closes carrying that word"        "$( rigStatus "$rigAskC" ):$( rigVerdict "$rigAskC" )" "reply-received:$rigComma"

echo "-- D. an option whose word closes on a colon, answered bare --"
rigAsk magic-developer decision "" $'Build: go on\nHold: wait'
rigAskD="$rigPend"
rigAnswer magic-developer rig-dev Build
rigAssert "D. the answer is applied, with that word"       "$( rigHas "$rigTmp/op.out" 'VERDICT: build' )" yes
rigAssert "D. the record closes carrying that word"        "$( rigStatus "$rigAskD" ):$( rigVerdict "$rigAskD" )" "reply-received:build"

echo "-- E. an option whose word closes on a full stop, answered bare --"
rigAsk magic-developer decision "" $'Hold. wait for the tests\nShip. go now'
rigAskE="$rigPend"
rigAnswer magic-developer rig-dev Hold
rigAssert "E. the answer is applied, with that word"       "$( rigHas "$rigTmp/op.out" 'VERDICT: hold' )" yes
rigAssert "E. the record closes carrying that word"        "$( rigStatus "$rigAskE" ):$( rigVerdict "$rigAskE" )" "reply-received:hold"

echo "-- F. a word no option starts with is refused --"
rigAsk magic-developer decision "" "$rigCommaOptions"
rigAskF="$rigPend"
rigAnswer magic-developer rig-dev Sail
rigAssert "F. it is refused as no verdict of this decision" "$( rigHas "$rigTmp/op.err" "sail is not a verdict of this decision" )" yes
rigAssert "F. the record stays open"                        "$( rigStatus "$rigAskF" )" reply-pending
rigAssert "F. and nothing is posted for it"                 "$( rigNew '"channel"' )" 0

echo "-- G. a question with no answer form takes a whole sentence --"
rigAsk magic-developer question "" ""
rigAskG="$rigPend"
rigAnswer magic-developer rig-dev 'the branch scoped way please'
rigAssert "G. the answer is applied"                       "$( rigHas "$rigTmp/op.out" "ESCALATION: $rigAskG answered" )" yes
rigAssert "G. with the sentence as its answer"             "$( rigHas "$rigTmp/op.out" 'VERDICT: the branch scoped way please' )" yes
rigAssert "G. the record closes carrying that sentence"    "$( rigStatus "$rigAskG" ):$( rigVerdict "$rigAskG" )" "reply-received:the branch scoped way please"

echo "-- H. a free-text question takes any word, even one that is no option --"
rigAsk magic-developer question "" ""
rigAskH="$rigPend"
rigAnswer magic-developer rig-dev none
rigAssert "H. the answer is applied, with that word"       "$( rigHas "$rigTmp/op.out" 'VERDICT: none' )" yes
rigAssert "H. the record closes carrying that word"        "$( rigStatus "$rigAskH" ):$( rigVerdict "$rigAskH" )" "reply-received:none"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ANSWER OPTION WORD CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	echo "  warn: an option is answered only by its word with a colon stripped, so a comma or a full stop closes the word out and its asker waits for an answer that never comes" >&2
	echo "  fix:  repair the option word in AgentsEscalationVerdict.awk (optionWordOf) and let --answer-escalation read a verdict by that one reader -- never the assertion" >&2
	exit 1
fi
printf 'ANSWER_OPTION_WORD: OK (%d assertions, offline)\n' "$rigPassCount"
