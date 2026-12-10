#!/usr/bin/env bash
## Behavioural check on asking for the access the apply tool refused, when the run pins MMDAPP to its own
## scratch tree -- the documented way a rig runs an entry point -- while the apply names the member's own
## workspace as its repository.
## Holds both halves of the item's Done-when:
##   (1) the refusal id the apply tool printed is a record in the store the member's own ask reads;
##   (2) a RequestPermission naming that id posts, its grant is written where the apply's own grant scan
##       reads it, and that scan then holds the path.
## Controls, in the same run: the same gate plans a path the member holds by the floor row, so no green
## below comes from a gate that refuses everything; an unknown id is refused by the ask; and a session that
## is not this run's own still resolves from the workspace, so the anchor cannot be read as any session.
set -u
: "${MDLT_ORIGIN:?MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
rigApplyTool="$rigPkg/sh-scripts/DistroAgentsTesting.fn.sh"
rigTools="$rigPkg/sh-scripts/DistroAgentsTools.fn.sh"
rigHarness="$rigPkg/sh-lib/harness/AgentsUniversalHarness.sh"
rigActor=magic-developer
rigSession=rig-refusal-ask
rigOther=rig-other-session

rigStop(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigApplyTool" ] || rigStop "the apply tool is not there: $rigApplyTool"
[ -f "$rigTools" ] || rigStop "the tools entry point is not there: $rigTools"
[ -f "$rigHarness" ] || rigStop "the harness is not there: $rigHarness"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsApplyRefusalAskCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigTempRemove "$rigTmp"' EXIT

rigPass=0 ; rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}

## The member's own workspace (runWs), where its session folder stands, and the scratch tree a rig pins
## MMDAPP to (pinWs). The apply names the member's own tree as its repository.
rigRunWs="$rigTmp/run-ws"
rigPinWs="$rigTmp/rig-ws"
rigLay(){ ## workspace
	mkdir -p "$1/.local/temp" "$1/.local/.agents" "$1/source/myx/p/d" "$1/.local/agents/sessions/$rigSession" "$rigTmp/bin" \
		|| rigStop "the rig could not be laid"
	printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$1/.local/.agents/magic-team.agent.env"
	printf 'SLACK_USER_TOKEN=rig-user-token-DEV\n' > "$1/.local/.agents/$rigActor.agent.env"
	printf 'one\ntwo\nthree\n' > "$1/source/myx/p/d/a.sh"
	mkdir -p "$1/scratch/base/myx/p/d" "$1/scratch/source/myx/p/d"
	cp -p "$1/source/myx/p/d/a.sh" "$1/scratch/base/myx/p/d/a.sh"
	LC_ALL=C sed 's/^two$/two MINE/' "$1/source/myx/p/d/a.sh" > "$1/scratch/source/myx/p/d/a.sh"
	printf 'myx/p/d/a.sh\n' > "$1/scratch/changed-files.txt"
	cp -p "$1/scratch/changed-files.txt" "$1/scratch/apply-order.txt"
	printf 'myx/p\n' > "$1/scratch/packages.txt"
	printf 'VERDICT: PASS\n' > "$1/scratch/reviewer.sh.reply"
	printf 'cat "$0.reply" || exit 3\n' > "$1/scratch/reviewer.sh"
}
rigLay "$rigRunWs"
rigLay "$rigPinWs"
cp "$rigPkg/sh-test/check-fixtures/harness-ask-check.curl.stub.sh" "$rigTmp/bin/curl" || rigStop "the fake curl is missing"
chmod +x "$rigTmp/bin/curl"
rigLive="$rigRunWs/source/myx/p/d/a.sh"

## The apply tool's plan: the member's own tree as its repository, MMDAPP pinned to the scratch tree, and
## the session folder the spawn proxy hands every run.
rigPlan(){
	( cd "$rigPinWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u MDAT_DATA_ROOT -u MDAT_DATA_ROOT_OF \
		MMDAPP="$rigPinWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_AGENT="$rigActor" MDAT_SESSION_ID="$rigSession" \
		MDAT_SPAWN_SESSION_ID="$rigSession" MDAT_SESSION_FOLDER="$rigRunWs/.local/agents/sessions/$rigSession" \
		MDAT_APPLY_REVIEW_STUB="$rigPinWs/scratch/reviewer.sh" \
		"$BASH" -c '. "$1" ; shift ; DistroAgentsTesting --apply-tool plan --repository "$@"' _ \
		"$rigApplyTool" "$rigRunWs" --scratch "$rigPinWs/scratch" ) > "$rigTmp/plan.out" 2>&1
}
## The ask's own reader, resolved the way the ask resolves it.
rigFind(){ ## id
	( cd "$rigRunWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_DATA_ROOT -u MDAT_DATA_ROOT_OF \
		MMDAPP="$rigRunWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_AGENT="$rigActor" MDAT_SESSION_ID="$rigSession" \
		MDAT_SPAWN_SESSION_ID="$rigSession" MDAT_SESSION_FOLDER="$rigRunWs/.local/agents/sessions/$rigSession" \
		"$BASH" -c '. "$1" ; shift ; if AgentsSessionRefusalHeadersInto "$1" "$2" ; then printf FOUND ; else printf NOT-FOUND ; fi' _ \
		"$rigPkg/sh-lib/session/AgentsTools.SessionStore.include" "$rigSession" "$1" ) 2>&1
}
## One RequestPermission by refusal id, through the harness's served path.
rigAsk(){ ## output file, refusal id, session
	: > "$rigTmp/curl.log"
	rm -f "$rigTmp/posts"
	( cd "$rigRunWs" && env -u MDAT_DATA_ROOT -u MDAT_SESSION_ID -u MDAT_DATA_ROOT_OF \
		MDAT_WORKSPACE_MODE=team-rig RIG_SCENARIO="$rigTmp" PATH="$rigTmp/bin:$PATH" RIG_CURL_LOG="$rigTmp/curl.log" \
		MMDAPP="$rigRunWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_SESSION_ID="$3" MDAT_SPAWN_AGENT="$rigActor" MDAT_HARNESS_WAIT_TIMEOUT=1 \
		MDAT_SESSION_FOLDER="$rigRunWs/.local/agents/sessions/$3" \
		bash "$rigHarness" --intern-tool RequestPermission <<< \
		"{\"to\":\"human-owner\",\"question\":\"May this run write the tree the apply refused?\",\"address_to\":\"human-owner\",\"refusal_id\":\"$2\",\"reason\":\"the apply of the staged lane\",\"task_ref\":\"rig check\"}" ) > "$1" 2> "$1.err"
}
rigPosts(){ LC_ALL=C awk 'END { print $0 + 0 ; }' "$rigTmp/posts" 2> /dev/null || printf 0 ; }
## The grant an answer writes, opened directly as the human-owner's, and then the apply's own scan of it.
rigGrant(){ ## refusal id
	( cd "$rigRunWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_DATA_ROOT -u MDAT_DATA_ROOT_OF \
		MMDAPP="$rigRunWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_AGENT="$rigActor" MDAT_SESSION_ID="$rigSession" \
		MDAT_SPAWN_SESSION_ID="$rigSession" MDAT_SESSION_FOLDER="$rigRunWs/.local/agents/sessions/$rigSession" \
		"$BASH" -c '. "$1" ; shift ; DistroAgentsTools --intern-op-permission-grant-open "$@"' _ \
		"$rigTools" human-owner --session-id "$rigSession" --refusal-id "$1" --kind session ) 2>&1 | LC_ALL=C sed -n '1,4p'
}
rigScanHolds(){
	( cd "$rigPinWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_DATA_ROOT -u MDAT_DATA_ROOT_OF \
		MMDAPP="$rigPinWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_AGENT="$rigActor" MDAT_SESSION_ID="$rigSession" \
		MDAT_SPAWN_SESSION_ID="$rigSession" MDAT_SESSION_FOLDER="$rigRunWs/.local/agents/sessions/$rigSession" \
		"$BASH" -c '. "$1" ; shift ; if AgentsToolsPermissionGrantScan "$1" "$2" Write "$3" hold > /dev/null 2>&1 ; then printf HOLDS ; else printf NOT-HOLDS ; fi' _ \
		"$rigPkg/sh-lib/grants/AgentsTools.PermissionHolds.include" "$rigRunWs/.local/agents/sessions/$rigSession" "$rigActor" "$rigLive" ) 2>&1
}

echo "-- the apply tool refuses a live path, with MMDAPP pinned to a scratch tree --"
rigPlan
rigId="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigTmp/plan.out" | head -1 )"
rigAssert "it prints one refusal id of its own shape" "$( [ -n "$rigId" ] && printf yes || printf no )" yes
rigAssert "and the refusal is a GRANT REFUSED line for that path" \
	"$( LC_ALL=C grep -c -x -F "GRANT REFUSED: $rigLive -- $rigActor holds no grant for it" "$rigTmp/plan.out" )" 1
[ -n "$rigId" ] || rigStop "the apply tool printed no refusal id, so the rest of this check has no subject"

echo "-- half one: that id is a record the member's own ask reads --"
rigAssert "its record stands in the member's own session folder" \
	"$( [ -f "$rigRunWs/.local/agents/sessions/$rigSession/$rigId.md" ] && printf yes || printf no )" yes
rigAssert "and not in the pinned tree's store" \
	"$( [ -f "$rigPinWs/.local/agents/sessions/$rigSession/$rigId.md" ] && printf yes || printf no )" no
rigAssert "the ask's own reader finds it" "$( rigFind "$rigId" )" FOUND

echo "-- half two: an ask by that id posts, and its grant lets the refused call run --"
rigAsk "$rigTmp/ask.out" "$rigId" "$rigSession"
rigAssert "the ask posts one message" "$( rigPosts )" 1
rigAssert "and is named as posted, not refused" \
	"$( LC_ALL=C grep -c '^WAIT-ID: ask:' "$rigTmp/ask.out" )" 1
rigAssert "and is not answered 'no refusal is recorded for this session'" \
	"$( LC_ALL=C grep -c "no refusal $rigId is recorded for this session" "$rigTmp/ask.out" )" 0
rigAssert "the grant is written for that refusal" "$( rigGrant "$rigId" | LC_ALL=C grep -c -x -F "GRANT: session $rigId" )" 1
rigAssert "and the apply tool's own grant scan then holds the path" "$( rigScanHolds )" HOLDS
rigPlan
rigAssert "and the refused call's own gate no longer refuses it" \
	"$( LC_ALL=C grep -c -x -F "GRANT REFUSED: $rigLive -- $rigActor holds no grant for it" "$rigTmp/plan.out" )" 0

echo "-- controls --"
## The same gate, on a live path the member holds by the floor row of its own workspace's .local/temp.
## Without this, a gate that refused everything would carry every assertion above.
rigFloorRepo="$rigPinWs/.local/temp/live"
rigFloorScratch="$rigTmp/floor-scratch"
mkdir -p "$rigFloorRepo/source/myx/p/d" "$rigFloorScratch/base/myx/p/d" "$rigFloorScratch/source/myx/p/d" \
	|| rigStop "the control's tree could not be laid"
printf 'one\ntwo\nthree\n' > "$rigFloorRepo/source/myx/p/d/a.sh"
cp -p "$rigFloorRepo/source/myx/p/d/a.sh" "$rigFloorScratch/base/myx/p/d/a.sh"
LC_ALL=C sed 's/^two$/two MINE/' "$rigFloorRepo/source/myx/p/d/a.sh" > "$rigFloorScratch/source/myx/p/d/a.sh"
printf 'myx/p/d/a.sh\n' > "$rigFloorScratch/changed-files.txt"
cp -p "$rigFloorScratch/changed-files.txt" "$rigFloorScratch/apply-order.txt"
printf 'myx/p\n' > "$rigFloorScratch/packages.txt"
( cd "$rigPinWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_DATA_ROOT -u MDAT_DATA_ROOT_OF \
	MMDAPP="$rigPinWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_AGENT="$rigActor" MDAT_SESSION_ID="$rigSession" \
	MDAT_SPAWN_SESSION_ID="$rigSession" MDAT_SESSION_FOLDER="$rigRunWs/.local/agents/sessions/$rigSession" \
	MDAT_APPLY_REVIEW_STUB="$rigPinWs/scratch/reviewer.sh" \
	"$BASH" -c '. "$1" ; shift ; DistroAgentsTesting --apply-tool plan --repository "$@"' _ \
	"$rigApplyTool" "$rigFloorRepo" --scratch "$rigFloorScratch" ) > "$rigTmp/floor.out" 2>&1
rigAssert "the control: the plan reads that file" \
	"$( LC_ALL=C grep -c '^at base: myx/p/d/a.sh' "$rigTmp/floor.out" )" 1
rigAssert "and a path the member holds by the floor row is not refused" \
	"$( LC_ALL=C grep -c 'GRANT REFUSED' "$rigTmp/floor.out" )" 0
rigAsk "$rigTmp/none.out" "refusal-00000000-0000-0000-0000-000000000000" "$rigSession"
rigAssert "an unknown id is refused, so no green above came from a reader that finds anything" \
	"$( LC_ALL=C grep -c 'is recorded for this session' "$rigTmp/none.out" )" 1
rigAssert "a session that is not this run's own still resolves from the workspace" \
	"$( cd "$rigPinWs" && env -u CLAUDE_CODE_SESSION_ID MMDAPP="$rigPinWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDAT_SESSION_ID="$rigOther" MDAT_SPAWN_SESSION_ID="$rigSession" MDAT_SESSION_FOLDER="$rigRunWs/.local/agents/sessions/$rigSession" \
		"$BASH" -c '. "$1" ; if AgentsSessionFolderInto d "$MMDAPP" "$2" ; then printf "%s" "$d" ; fi' _ \
		"$rigPkg/sh-lib/session/AgentsTools.SessionStore.include" "$rigOther" 2>/dev/null )" \
	"$rigPinWs/.local/agents/sessions/$rigOther"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ APPLY REFUSAL ASK CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'APPLY_REFUSAL_ASK: OK (%d assertions, offline, throwaway rig)\n' "$rigPass"
