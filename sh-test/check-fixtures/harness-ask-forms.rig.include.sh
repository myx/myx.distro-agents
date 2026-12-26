#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## The rig the checks of the asking tools share (AgentsHarnessAskFormsCheck, AgentsHarnessAskRevisionsCheck,
## AgentsHarnessAskGrantsCheck): the temp tree of the check, the fake curl first on PATH, and the helpers a scenario is run and
## read with. Sourced with the name of the check:
##   . "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-forms.rig.include.sh" <check name> || exit 1
##

rigMember="magic-tester"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -n "${1:-}" ] || rigRefuse "the ask forms rig was sourced with no check name"
ls "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsUniversalHarness.sh > /dev/null 2>&1 || rigRefuse "no harness at the origin this workspace resolves: $MDLT_ORIGIN"
[ -r "${MDAT_SKILLSET_ROOT:-}/$rigMember/$rigMember.basic.md" ] || rigRefuse "MDAT_SKILLSET_ROOT does not hold $rigMember, so the tool would have no identity to send under"

mkdir -p "$MMDAPP/.local/temp" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
## A kept process is signalled through the rig's one helper, sourced before the fake curl goes on PATH.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package"
rigTmp="$( rigTempDir "$1" )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigTempRemove "$rigTmp"' EXIT
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-copy.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
mkdir -p "$rigTmp/bin"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-forms.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
export PATH
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check could issue real requests"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
rigHolds(){ ## file, text
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	case "$( < "$1" )" in
		*"$2"*) printf 'yes' ;;
		*)      printf 'no' ;;
	esac
}
rigFirstLine(){ ## file
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	awk 'NR == 1 { firstLine = $0 ; } END { if ( NR == 0 ) { firstLine = "empty-output" ; } print firstLine ; }' "$1"
}
rigCalls(){ ## method
	awk -v wantMethod="$1" '$0 == wantMethod { hitCount++ ; } END { print hitCount + 0 ; }' "$RIG_CURL_LOG" 2> /dev/null || printf 'no-such-log'
}
rigVerdictLine(){
	awk '/^VERDICT: / { print ; verdictSeen = 1 ; exit ; } END { if ( ! verdictSeen ) { print "no-verdict-line" ; } ; }' "$rigScenarioDir/out"
}
rigRecordFile(){
	local recordFile
	for recordFile in "$rigScenarioDir/ws/.local/agents/pending"/*.md "$rigScenarioDir/ws/.local/agents/pending/closed"/*.md ; do
		[ ! -f "$recordFile" ] || { printf '%s' "$recordFile" ; return 0 ; }
	done
	printf '%s' "$rigScenarioDir/no-record"
}
rigRecordCount(){
	local recordCount=0 recordFile
	for recordFile in "$rigScenarioDir/ws/.local/agents/pending"/*.md "$rigScenarioDir/ws/.local/agents/pending/closed"/*.md ; do
		[ ! -f "$recordFile" ] || recordCount=$(( recordCount + 1 ))
	done
	printf '%s' "$recordCount"
}
rigRecordField(){ ## field
	LC_ALL=C awk -v wantKey="$1" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/harness/AgentsHarnessAskRecordField.awk" "$( rigRecordFile )" 2> /dev/null || printf 'no-record'
}
rigRefusal(){ ## output file -> the refusal id it printed
	LC_ALL=C sed -n '/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/{s//\1/p;q;}' "$1"
}
rigRecordId(){
	local recordId
	recordId="$( rigRecordFile )" ; recordId="${recordId##*/}"
	printf '%s' "${recordId%.md}"
}
## The emoji placed on, or taken off, one post, in the order asked for.
rigReacted(){ ## reactions|reactions.removed, ts suffix
	awk -v wantTs="1700000001.$2" '$1 == wantTs { reactNames = reactNames ( reactNames == "" ? "" : " " ) $2 ; } END { print reactNames ; }' "$rigScenarioDir/$1" 2> /dev/null
}

## The text a post or an edit carries, as sent.
rigTextOf(){ ## body file
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/harness/AgentsHarnessAskTextOf.awk" "$1"
}
## What an edit must carry: the post's text less How to answer; a permission's refusal line stays.
rigClosedOf(){ ## the body file of the post
	rigTextOf "$1" | sed -e 's/\\n\\n\*\*✅ How to answer\*\*.*\(\\n\\n_Refusal:_ .*\)$/\1/' -e 's/\\n\\n\*\*✅ How to answer\*\*.*$//'
}
## An edit as the send builds one: <names the post>:<has blocks>:<has How to answer>.
rigEditShape(){ ## edit body file, ts of the post
	[ -f "$1" ] || { printf 'no-such-file' ; return 0 ; }
	awk -v wantFirst="\"ts\":\"$2\"" -v wantSecond='"blocks":[' -v wantThird="How to answer" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/harness/AgentsHarnessAskLineCounts.awk" "$1"
}

rigScenarioDir=""
rigScenarioName="" ; rigScenarioRemind=off
rigStart(){ ## scenario directory name
	rigScenarioName="$1"
	## The wait's own reminder stays on only in the scenarios whose subject is the reminder: elsewhere a slow call would post one and shift every count.
	case "$1" in *reminded*) rigScenarioRemind=on ;; *) rigScenarioRemind=off ;; esac
	rigScenarioDir="$rigTmp/$1"
	mkdir -p "$rigScenarioDir/ws/.local/.agents" "$rigScenarioDir/ws/.local/agents" "$rigScenarioDir/ws/IN" "$rigScenarioDir/ws/OUT"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' \
		> "$rigScenarioDir/ws/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-TESTER\n' > "$rigScenarioDir/ws/.local/.agents/$rigMember.agent.env"
	RIG_CURL_LOG="$rigScenarioDir/curl.log"
	export RIG_CURL_LOG
	: > "$RIG_CURL_LOG"
}

## One thread as conversations.replies returns it: the first message with what the scenario puts on it, then later ones.
rigThread(){ ## first message ts suffix, its extra fields (may be empty), later messages (may be empty)
	printf '{"ok":true,"messages":[{"ts":"1700000001.%s","user":"URIGSELF1","text":"first"%s}%s],"has_more":false}\n' \
		"$1" "$2" "$3" > "$rigScenarioDir/replies.json"
}
rigBoth='"URIGSELF1","URIGOWNER"'
rigSelf='"URIGSELF1"'
rigReactions(){ ## users (a JSON list body), reaction names...
	local reactUsers="$1" reactOut="" reactName
	shift
	for reactName in "$@" ; do
		reactOut="$reactOut${reactOut:+,}{\"name\":\"$reactName\",\"count\":2,\"users\":[$reactUsers]}"
	done
	printf ',"reactions":[%s]' "$reactOut"
}
rigMessage(){ ## ts suffix, user, text, optional extra fields
	printf ',{"ts":"1700000001.%s","user":"%s","text":"%s","thread_ts":"1700000001.000101"%s}' "$1" "$2" "$3" "${4:-}"
}

## One served call. An unanswered ask re-waits for ever, so the guard bounds it; from-read counts from the first thread read.
rigCall(){ ## guard seconds, tool, argument object, optional from-read -- rc 1 where the guard had to end it
	local callPid callLeft callStartLeft=120 callReads callArgs="{\"sync\":true,${3#\{}"
	## Every call runs to its own end: a harness call returns early as a task once its window passes, and the guard here is the bound.
	[ "$3" != '{}' ] || callArgs='{"sync":true}'
	## Wait takes no sync: it is the one tool that always runs to its own end.
	[ "$2" != Wait ] || callArgs="$3"
	callReads="$( rigCalls conversations.replies )"
	set -m
	( cd "$rigScenarioDir/ws" && printf '%s' "$callArgs" | env -u MDAT_DATA_ROOT -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_ENTRYPOINT ${rigHome:+HOME="$rigHome"} \
		MDAT_SPAWN_SESSION_ID="rig-forms-$rigScenarioName" RIG_SCENARIO="$rigScenarioDir" MMDAPP="$rigScenarioDir/ws" MDAT_SPAWN_AGENT="$rigMember" MDAT_HARNESS_WAIT_TIMEOUT=1 MDAT_WAIT_REMIND="$rigScenarioRemind" \
		bash "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsUniversalHarness.sh --intern-tool "$2" --access-read-root "$rigScenarioDir/ws" --access-write-root "$rigScenarioDir/ws/IN" ) > "$rigScenarioDir/out" 2> "$rigScenarioDir/err" &
	callPid=$!
	set +m
	rigProcNote "$callPid"
	callLeft="$1"
	while kill -0 "$callPid" 2> /dev/null && [ "$callLeft" -gt 0 ] ; do
		sleep 1
		if [ "${4:-}" = "from-read" ] && [ "$callStartLeft" -gt 0 ] && [ "$( rigCalls conversations.replies )" = "$callReads" ] ; then
			callStartLeft=$(( callStartLeft - 1 ))
			continue
		fi
		callLeft=$(( callLeft - 1 ))
	done
	if kill -0 "$callPid" 2> /dev/null ; then
		{ rigProcGroupSignal TERM "$callPid" || : ; sleep 1 ; rigProcGroupSignal KILL "$callPid" || : ; wait "$callPid" || : ; } 2> /dev/null
		return 1
	fi
	wait "$callPid" 2> /dev/null || :
}

## One post filled straight from its template, as the tool fills it.
rigFill(){ ## want, template, form -- the slots come from the caller's environment
	ASKP_WANT="$1" ASKP_FORM="$3" LC_ALL=C awk -f "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsToolingTemplateFill.awk -f "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsAskPostFill.awk "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/"$2" 2>&1
}

rigAsk='"to":"magic-team","address_to":"URIGOWNER"'
rigOptions='"options":"alpha -- the unit checks\nbeta -- the lint\ngamma -- the smoke run"'

