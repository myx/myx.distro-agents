#!/usr/bin/env bash
## Behavioural check on a wait's source set: the floor is always watched and the list beside it is edited only as asked.
## Offline: file sources, one open question, and a curl that fails at once.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents"
[ -f "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: the operation is not at the origin this workspace resolves -- refusing to report a result" >&2 ; exit 1 ; }

. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWaitSourceSetCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigMember="magic-tester" rigSession="rig-source-set"
rigState="$rigWs/.local/agents/sessions/$rigSession/wait/state"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/sessions/$rigSession" "$rigWs/.local/agents/pending" "$rigTmp/bin" "$rigTmp/data" "$rigTmp/skills/$rigMember" || exit 1
printf 'SLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SLACK_BOT_TOKEN=rig-bot-token-TEAM\nSLACK_USER_TOKEN=rig-user-token-RIG\n' > "$rigWs/.local/.agents/$rigMember.agent.env"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
printf '#!/bin/sh\nexit 22\n' > "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" || exit 1
printf '%s\n' '---' 'status: reply-pending' "owner: $rigMember" "host: $( hostname -s )" "session-id: $rigSession" 'kind: question' \
	'address-to: human-owner' 'channel: DRIGSET01' 'question-ts: 500.000001' 'thread-ts: 500.000001' 'addressees: URIGHUMAN1' 'asked-at: 2026-01-01 00:00 +0000' '---' '' '# Question asked' '' 'rig question' \
	> "$rigWs/.local/agents/pending/rig-set-ask.md"
for rigName in one two three four once ; do : > "$rigTmp/$rigName.txt" ; done

rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 ))
	else
		rigFailCount=$(( rigFailCount + 1 ))
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
rigBin="$rigTmp/bin" rigThreads="" rigScenario="" rigCache="" rigTrace="" rigOwnThread="" rigOrigin="$MDLT_ORIGIN"
rigWait(){ ## the operation's arguments after the member; a bound of 0 unless the call names its own
	env -i "PATH=$rigBin:$PATH" "HOME=$rigTmp" "MMDAPP=$rigWs" "MDAT_DATA_ROOT=$rigTmp/data" "MDAT_SKILLSET_ROOT=$rigTmp/skills" "MDLT_ORIGIN=$rigOrigin" "SHELLOPTS=$rigTrace" "MDAT_SESSION_THREAD=$rigOwnThread" MDAT_WAIT_REMIND=off "MDAT_CONVERSATION_THREADS=$rigThreads" "RIG_SCENARIO=$rigScenario" "MDAT_SLACK_THREAD_CACHE_SECONDS=$rigCache" \
		bash "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --wait-for-input --team-member "$rigMember" --wait-session-id "$rigSession" "$@" > "$rigTmp/out" 2> "$rigTmp/err"
}
rigHead(){ sed -n '1s/ (.*//;1p' "$rigTmp/out" ; }
## The named sources a list holds, by the file's stem, in name order; then the floor's replies and the open question.
rigHeld(){ ## a file holding a `sources:` or `# sources:` line
	sed -n 's/^\(# \)\{0,1\}sources: //p' "$1" 2> /dev/null | tr ' ' '\n' | sed -n -e "s|^file:$rigTmp/\(.*\)\.txt\$|\1|p" -e 's/^replies:.*/floor/p' -e 's/^ask:.*/ask/p' -e 's/^slack:.*:conversation$/conv/p' -e 's/^tagged:.*/tagged/p' -e 's/^slack:holding-calls$/held/p' | sort | tr '\n' ' '
}

echo "-- added sources stay, call after call --"
rigWait --sources-add --wait-source ask:rig-set-ask
rigWait --wait-default --wait-timeout 0 --wait-source "file:$rigTmp/one.txt"
rigWait --wait-default --wait-timeout 0 --wait-source "file:$rigTmp/two.txt"
rigAssert "a second call keeps the first call's source, the question and the floor" "$( rigHeld "$rigState" )" "ask floor one two "

echo "-- once waits on its own sources and the floor, and edits nothing --"
rigBefore="$( cksum < "$rigState" )"
rigWait --wait-once --wait-timeout 0 --wait-source "file:$rigTmp/once.txt"
rigAssert "it watches the named source and the floor only" "$( rigHeld "$rigTmp/out" )" "floor once "
rigAssert "the stored list is byte for byte what it was" "$( cksum < "$rigState" )" "$rigBefore"

echo "-- replace drops the added ones, keeps the floor and the open question --"
rigWait --wait-replace --wait-timeout 0 --wait-source "file:$rigTmp/three.txt"
rigAssert "the list is the new source, the floor and the open question" "$( rigHeld "$rigState" )" "ask floor three "

echo "-- a floor source cannot be dropped --"
rigWait --sources-drop --wait-source "replies:$rigSession" --wait-source "file:$rigTmp/three.txt"
rigAssert "the drop is taken" "$( rigHead )" "WAIT-RESULT: DROPPED"
rigAssert "the added source left and the floor stayed" "$( rigHeld "$rigState" )" "ask floor "
rigAssert "the result says the floor source stays" "$( grep -c -x "# replies:$rigSession is a floor source, so it stays" "$rigTmp/out" )" "1"

echo "-- reset returns to the floor --"
rigWait --sources-add --wait-source "file:$rigTmp/four.txt"
rigWait --sources-reset --wait-source "file:$rigTmp/four.txt"
rigAssert "a reset that names a source is refused" "$( rigHead )" "WAIT-RESULT: ERROR"
rigWait --sources-reset
rigAssert "a reset closes the list" "$( rigHead )" "WAIT-RESULT: CLOSED"
rigAssert "a reset keeps the floor and the open question" "$( rigHeld "$rigState" )" "ask floor "
rigWait --read-from-sources --wait-source "file:$rigTmp/four.txt"
rigAssert "a read that names a source is refused" "$( rigHead )" "WAIT-RESULT: ERROR"
rigWait --read-from-sources --wait-timeout 5
rigAssert "a read after a reset does not block" "$( grep -c '^# waited: [0-9]*s of 0s bound' "$rigTmp/out" )" "1"
rigAssert "and holds the floor and the open question" "$( rigHeld "$rigTmp/out" )" "ask floor "

echo "-- a thread source may be added --"
rigWait --sources-add --wait-source slack:DRIGCONV01:100.000001:conversation
rigAssert "a conversation thread is added" "$( rigHead )" "WAIT-RESULT: ADDED"
rigWait --sources-add --wait-source slack:DRIGCONV01:100.000001
rigAssert "a plain thread is still refused" "$( rigHead )" "WAIT-RESULT: ERROR"

echo "-- the session's threads fill the set at the start and after a reset only --"
rigSession="rig-source-fill" ; rigState="$rigWs/.local/agents/sessions/$rigSession/wait/state" ; rigThreads="DRIGCONV01:100.000001"
mkdir -p "$rigWs/.local/agents/sessions/$rigSession"
rigWait --wait-default --wait-timeout 0
rigAssert "the first bare wait fills the set" "$( rigHeld "$rigState" )" "conv floor "
rigWait --sources-drop --wait-source slack:DRIGCONV01:100.000001:conversation
rigWait --wait-default --wait-timeout 0
rigAssert "a later bare wait adds nothing" "$( rigHeld "$rigState" )" "floor "
rigWait --wait-once --wait-timeout 0
rigAssert "once with no source holds the floor alone" "$( rigHeld "$rigTmp/out" )" "floor "
rigWait --sources-reset
rigWait --wait-default --wait-timeout 0
rigAssert "a bare wait after a reset fills the set again" "$( rigHeld "$rigState" )" "conv floor "
rigWait --wait-replace --wait-timeout 0 --wait-source "file:$rigTmp/one.txt"
rigWait --wait-default --wait-timeout 0
rigAssert "a bare wait after a replace adds nothing" "$( rigHeld "$rigState" )" "floor one "
rigThreads=""

echo "-- a holding marker leaves the stored set as it was --"
rigSession="rig-source-held" ; rigState="$rigWs/.local/agents/sessions/$rigSession/wait/state"
mkdir -p "$rigWs/.local/agents/sessions/$rigSession" "$rigWs/.local/agents/schedule"
rigWait --wait-default --wait-timeout 0 --wait-source "tagged:$rigMember" --wait-source "file:$rigTmp/one.txt"
rigBefore="$( sed -n 's/^sources: //p' "$rigState" )"
rigBases="$( cd "${rigState%/*}" && echo base.* )"
printf '1\n' > "$rigWs/.local/agents/schedule/holding"
rigWait --wait-continue --wait-timeout 0
rigAssert "a held continue waits on the held source" "$( rigHeld "$rigTmp/out" )" "floor held "
rigAssert "and stores nothing over the set" "$( sed -n 's/^sources: //p' "$rigState" )" "$rigBefore"
rigWait --wait-default --wait-timeout 0 --wait-source "file:$rigTmp/two.txt"
rigAssert "a held default adds its named source to the set" "$( rigHeld "$rigState" )" "floor one tagged two "
rigAssert "and keeps the stored baselines" "$( cd "${rigState%/*}" && echo base.* )" "$rigBases"
rm -f "$rigWs/.local/agents/schedule/holding"

echo "-- once reads from the stored floors --"
rigSession="rig-source-once" ; rigState="$rigWs/.local/agents/sessions/$rigSession/wait/state" ; rigScenario="$rigTmp/scenario" ; rigBin="$rigTmp/bin-slack"
mkdir -p "$rigWs/.local/agents/sessions/$rigSession" "$rigScenario" "$rigBin" || exit 1
cp "$rigPackage/sh-test/check-fixtures/wait-own-post-replies.curl.stub.sh" "$rigBin/curl" && chmod +x "$rigBin/curl" || exit 1
rigParent='{"ts":"100.000001","thread_ts":"100.000001","user":"URIGHUMAN1","text":"rig parent"}'
printf '{"ok":true,"messages":[%s],"has_more":false}\n' "$rigParent" > "$rigScenario/replies.DRIGCONV01.100.000001.json"
rigWait --wait-default --wait-timeout 0 --wait-since-utime 150 --wait-source slack:DRIGCONV01:100.000001:conversation
printf '{"ok":true,"messages":[%s,{"ts":"200.000001","thread_ts":"100.000001","user":"URIGHUMAN1","text":"rig later"}],"has_more":false}\n' "$rigParent" > "$rigScenario/replies.DRIGCONV01.100.000001.json"
rigCache=0
## The session's record of when a source was last checked is dropped, or its TTL holds the read back.
rm -f "${rigState%/*}/probed"
rigWait --wait-once --wait-timeout 0 --wait-source slack:DRIGCONV01:100.000001:conversation
rigAssert "a message since the stored floor is brought" "$( grep -c 'rig later' "$rigTmp/out" )" "1"

echo "-- the served Wait names no source its caller did not --"
rigStub="$rigTmp/origin/myx/myx.distro-agents/sh-scripts"
mkdir -p "$rigStub" "$rigTmp/scratch" && cp -R "$rigPackage/sh-lib" "${rigStub%/*}/" || exit 1
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@" > "$HOME/argv"\necho "WAIT-RESULT: TIMEOUT"\n' > "$rigStub/DistroAgentsTools.fn.sh" && chmod +x "$rigStub/DistroAgentsTools.fn.sh" || exit 1
env -i "PATH=$PATH" "HOME=$rigTmp" "MMDAPP=$rigWs" "MDLT_ORIGIN=$rigTmp/origin" "rigPackage=$rigPackage" bash -c '
	. "$rigPackage/sh-lib/harness/AgentsHarnessWait.decl.include" || exit 1
	AgentsHarnessDismissedBy(){ return 1 ; }
	AgentsToolsMemberWaitSourcesDefault(){ echo slack:DRIGCONV01:100.000001:conversation ; }
	harnessAgent=magic-tester harnessScratch="$HOME/scratch" harnessCurrentName=session-current harnessParentName=session-parent
	AgentsHarnessToolWait "" 0 "" "" "" "" default "" "" "" "" ask
' > "$rigTmp/out" 2> "$rigTmp/err"
rigAssert "a bare default call reaches the operation" "$( grep -c -x -e '--wait-default' "$rigTmp/argv" )" "1"
rigAssert "and names no source" "$( grep -c -x -e '--wait-source' "$rigTmp/argv" )" "0"

. "$rigPackage/sh-test/check-fixtures/wait-source-set-cases.include.sh" || exit 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WAIT SOURCE SET CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_SOURCE_SET: OK (%d assertions, offline)\n' "$rigPassCount"
