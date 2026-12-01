#!/usr/bin/env bash
## Behavioural check of the ask-thread readers on the kept keys of the pending store (AgentsTools.AskThread.include): a question's own
## number and the count of its thread (Standing), the other questions of its thread (Others), whether a thread is a question's own
## (RootTag), the earlier ask to the same addressee (Find) and the first number to an addressee (NextTag) are answered from
## pending-store-keys.kept, open and closed records alike, and no reader walks the store while that list stands. The asks are opened
## and closed by their own operations. Offline: a temp workspace, a fake curl first on PATH.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
## The subject by its functions' name, wherever their include stands.
rigLib="$( LC_ALL=C grep -l '^AgentsToolsAskThreadStanding()' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigLib" ] || rigRefuse "no include of the package defines AgentsToolsAskThreadStanding"
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin: $rigTool"
rigTmp="$( mktemp -d "$MMDAPP/.local/temp/mdat-tests/AgentsAskThreadKeptKeysCheck.XXXXXX" )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigStore="$rigTmp/ws/.local/agents/pending"
mkdir -p "$rigStore" "$rigTmp/shim" "$rigTmp/home" "$rigTmp/skills" "$rigTmp/data" "$rigTmp/bin" "$rigTmp/scenario" "$rigTmp/ws/.local/.agents" || rigRefuse "the rig folders could not be made"
## Nothing here should reach Slack; the Slack-shaped fake curl is first on PATH in case anything tries.
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
rigOp(){ ## output name, op, arguments... (stdin passes through)
	local opName="$1" ; shift
	( cd "$rigTmp/ws" && env -u MDAT_SPAWN_AGENT -u MDAT_SPAWN_SESSION_ID MDAT_WORKSPACE_MODE=team-rig PATH="$rigTmp/bin:$PATH" \
		RIG_SCENARIO="$rigTmp/scenario" RIG_CURL_LOG="$rigTmp/scenario/curl.log" HOME="$rigTmp/home" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_DATA_ROOT="$rigTmp/data" bash "$rigTool" "$@" ) > "$rigTmp/$opName.out" 2> "$rigTmp/$opName.err" \
		|| rigRefuse "the $1 of $opName failed: $( cat "$rigTmp/$opName.err" )"
}
rigAsk(){ ## name, address-to, channel, question-ts, thread-ts, question-tag, question-key, where it was asked: an open ask by its own operation
	printf 'A rig question, %s?\n' "$1" | rigOp "$1" --intern-op-pending-reply-open keeper-rig --to "$8" --address-to "$2" --channel "$3" \
		--question-ts "$4" --thread-ts "$5" --question-tag "$6" --question-key "$7" --ask-identity bot
}
rigAsk ask-a magic-coordinator CRIG00001 1700000001.000100 1700000001.000100 Q1 rig-key-a magic-team
rigAsk ask-b magic-coordinator CRIG00001 1700000002.000200 1700000001.000100 Q2 rig-key-b CRIG00001:1700000001.000100
rigOp close-b --intern-op-pending-reply-close "$( head -1 "$rigTmp/ask-b.out" )" --if-open --status reply-received --verdict yes --answered-by URIGOWNER
rigAsk ask-c magic-tester CRIG00002 1700000003.000300 1700000003.000300 Q1 rig-key-c magic-team
## A second closed record, to an addressee no row reads, so a read of the one closed record the kept list names is fewer than all of closed/.
rigAsk ask-d magic-architect CRIG00003 1700000004.000400 1700000004.000400 Q1 rig-key-d magic-team
rigOp close-d --intern-op-pending-reply-close "$( head -1 "$rigTmp/ask-d.out" )" --if-open --status reply-received --verdict yes --answered-by URIGOWNER
## An open ask to the same person under another key, in its own thread: a find that reads every ask to that person opens it.
rigAsk ask-e magic-coordinator CRIG00004 1700000005.000500 1700000005.000500 Q1 rig-key-e magic-team
rigAskA="$( head -1 "$rigTmp/ask-a.out" )"
[ -f "$rigStore/$rigAskA.md" ] && [ -n "$( ls "$rigStore/closed" 2> /dev/null )" ] || rigRefuse "the operations did not leave an open and a closed ask in the store"
## The store's stamps set back, so the list the first read keeps stands for every read after it.
touch -t 202001010000 "$rigStore" "$rigStore/closed" || rigRefuse "the stamps of the store could not be set back"
rigRun(){ ## function and its arguments -- run as the tooling runs it, the shim first on PATH where rigShim is set
	( PATH="${rigShim:+$rigTmp/shim:}$PATH" MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$1" ; shift ; "$@"' rig "$rigLib" "$@" )
}
rigRun AgentsToolsAskThreadStanding CRIG00001 1700000001.000100 > /dev/null
## A walk: a line naming pending/ or pending/closed/ itself, or every record of either folder; the kept list beside the store is neither.
rigStoreWalks(){
	LC_ALL=C awk -v storePath="$rigStore" \
		-v openRecords="$( ls "$rigStore" | LC_ALL=C awk '/[.]md$/ { openCount++ ; } END { print openCount + 0 ; }' )" \
		-v closedRecords="$( ls "$rigStore/closed" | LC_ALL=C awk '/[.]md$/ { closedCount++ ; } END { print closedCount + 0 ; }' )" '{
		lineRest = $0 ; openNamed = 0 ; closedNamed = 0 ; folderNamed = 0
		while ( ( storeAt = index( lineRest, storePath ) ) > 0 ) {
			lineRest = substr( lineRest, storeAt + length( storePath ) )
			storeTail = lineRest ; sub( / .*/, "", storeTail )
			if ( storeTail == "" || storeTail == "/" || storeTail == "/closed" || storeTail == "/closed/" ) folderNamed = 1
			else if ( storeTail ~ /^\/closed\/[^\/]*[.]md$/ ) closedNamed++
			else if ( storeTail ~ /^\/[^\/]*[.]md$/ ) openNamed++
		}
		if ( folderNamed || ( openRecords > 0 && openNamed >= openRecords ) || ( closedRecords > 0 && closedNamed >= closedRecords ) ) storeWalks++
	} END { print storeWalks + 0 ; }' "$rigTmp/shim.log"
}

## A shim before each reader on PATH notes the words it is given.
for rigTool in grep awk sed cat find ; do
	rigReal="$( command -v "$rigTool" )" || rigRefuse "no $rigTool on PATH"
	printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "%s"\nexec "%s" "$@"\n' "$rigTmp/shim.log" "$rigReal" > "$rigTmp/shim/$rigTool" || rigRefuse "the $rigTool shim could not be written"
	chmod +x "$rigTmp/shim/$rigTool" || rigRefuse "the $rigTool shim could not be made runnable"
done
: > "$rigTmp/shim.log"
rigShim=yes

echo "-- the readers answer from the kept keys, open and closed records alike --"
rigAssert "a question's own number, and the two questions its thread holds, the closed one among them" \
	"$( rigRun AgentsToolsAskThreadStanding CRIG00001 1700000001.000100 )" "Q1"$'\t'"2"
rigClosedEpoch="$( LC_ALL=C awk -F': ' '$1 == "resolved-epoch" { print $2 ; exit ; }' "$rigStore/closed/$( head -1 "$rigTmp/ask-b.out" ).md" )"
rigAssert "the other question of that thread, closed at its second" "$( rigRun AgentsToolsAskThreadOthers CRIG00001 1700000001.000100 )" "1700000002.000200/$rigClosedEpoch"
rigAssert "the thread is a question's own, and its number" "$( rigRun AgentsToolsAskThreadRootTag CRIG00001 1700000001.000100 )" "Q1"
rigAssert "an open ask with the same key to the same addressee is a duplicate" \
	"$( rigRun AgentsToolsAskThreadFind magic-team magic-coordinator rig-key-a keeper-rig | LC_ALL=C cut -f1,2 )" "DUPLICATE"$'\t'"$rigAskA"
rigAssert "a closed one goes back into its own thread, under its own number" \
	"$( rigRun AgentsToolsAskThreadFind magic-team magic-coordinator rig-key-b keeper-rig | LC_ALL=C cut -f1-4 )" "SAME"$'\t'"CRIG00001"$'\t'"1700000001.000100"$'\t'"Q2"
rigAssert "an ask to another addressee is new" "$( rigRun AgentsToolsAskThreadFind magic-team magic-developer rig-key-c keeper-rig )" "NEW"$'\t'"Q1"
rigAssert "the first number to an addressee is above the highest its records carry, the closed one among them" \
	"$( rigRun AgentsToolsAskThreadNextTag magic-coordinator )" "Q3"
rigAssert "no reader walked the store while the kept list stood" "$( rigStoreWalks )" 0
## A record is read by the shell's own read, which no shim sees: an unreadable record names itself on stderr wherever it is opened.
rigAskEFile="$rigStore/$( head -1 "$rigTmp/ask-e.out" ).md"
chmod 000 "$rigAskEFile" || rigRefuse "the record of ask-e could not be made unreadable"
rigAssert "control: an open of the unreadable record names it on stderr" "$( { : < "$rigAskEFile" ; } 2>&1 | LC_ALL=C awk -v fileName="$rigAskEFile" 'index( $0, fileName ) { openCount++ ; } END { print openCount + 0 ; }' )" 1
rigAssert "a find of one key opens no ask of another key to the same person" "$( rigRun AgentsToolsAskThreadFind magic-team magic-coordinator rig-key-a keeper-rig 2>&1 > /dev/null | LC_ALL=C awk -v fileName="$rigAskEFile" 'index( $0, fileName ) { openCount++ ; } END { print openCount + 0 ; }' )" 0
chmod 644 "$rigAskEFile" || rigRefuse "the record of ask-e could not be made readable again"

## The control: with the stamp moved, as a write to the store moves it, the keys are read again from the store, and the shim sees that walk.
touch "$rigStore"
: > "$rigTmp/shim.log"
rigRun AgentsToolsAskThreadStanding CRIG00001 1700000001.000100 > /dev/null
rigAssert "control: a walk of the store is seen by the shim" "$( [ "$( rigStoreWalks )" -gt 0 ] && printf 'seen' )" "seen"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ASK THREAD KEPT KEYS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'ASK_THREAD_KEPT_KEYS: OK (%d assertions, offline, temp workspace only)\n' "$rigPassCount"
