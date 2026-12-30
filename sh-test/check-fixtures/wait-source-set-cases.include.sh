## The further cases of AgentsWaitSourceSetCheck.test.sh, sourced by it after its rig is built.
rigBin="$rigTmp/bin" rigScenario="" rigCache="" rigThreads=""
rigSessionIs(){ ## session id
	rigSession="$1" ; rigState="$rigWs/.local/agents/sessions/$rigSession/wait/state"
	mkdir -p "$rigWs/.local/agents/sessions/$rigSession"
}
rigLeftover(){ ## how many temp files of the state are left
	find "${rigState%/*}" -name 'state.*' 2> /dev/null | wc -l | tr -d ' '
}

echo "-- every mode that uses the stored set fills it at the start and after a reset --"
rigSessionIs rig-fill-modes ; rigThreads="DRIGCONV01:100.000001"
rigWait --wait-default --wait-timeout 0 --wait-source "file:$rigTmp/one.txt"
rigAssert "a first default naming a source adds that source and no thread" "$( rigHeld "$rigState" ):$( grep -c -x 'filled: true' "$rigState" )" "floor one :0"
rigWait --sources-reset
rigWait --wait-once --wait-timeout 0
rigAssert "once after a reset watches the session's threads" "$( rigHeld "$rigTmp/out" )" "conv floor "
rigAssert "and persists no fill" "$( rigHeld "$rigState" )" "floor "
rigWait --wait-continue --wait-timeout 0
rigAssert "a continue after a reset fills the set" "$( rigHeld "$rigState" )" "conv floor "
rigWait --sources-reset
rigWait --sources-add --wait-source "file:$rigTmp/two.txt"
rigAssert "an add after a reset fills the set first" "$( rigHeld "$rigState" )" "conv floor two "
rigWait --sources-reset
rigWait --sources-drop --wait-source slack:DRIGCONV01:100.000001:conversation
rigWait --wait-default --wait-timeout 0
rigAssert "a drop after a reset takes a filled thread out for good" "$( rigHeld "$rigState" )" "floor "
rigThreads=""

echo "-- a held wait with an addressee, and a held replace --"
rigSessionIs rig-held-more
rigWait --wait-default --wait-timeout 0 --wait-source "tagged:$rigMember" --wait-source "file:$rigTmp/one.txt"
printf '1\n' > "$rigWs/.local/agents/schedule/holding"
rigWait --wait-default --wait-timeout 0 --wait-source slack:DRIGCONV01:300.000001
rigAssert "a held default still refuses a thread with no addressee" "$( rigHead )" "WAIT-RESULT: ERROR"
rigWait --wait-default --wait-timeout 0 --wait-since-utime 150 --wait-addressee URIGHUMAN1 --wait-source slack:DRIGCONV01:200.000001
rigAssert "a held default with an addressee waits" "$( rigHead )" "WAIT-RESULT: TIMEOUT"
rigAssert "and stores the addressee with its thread" "$( grep -c -x -e 'addressee: URIGHUMAN1 *' -e 'floor slack:DRIGCONV01:200.000001 150' "$rigState" )" "2"
rigWait --wait-replace --wait-timeout 0 --wait-source "file:$rigTmp/two.txt"
rigAssert "a held replace leaves the newly named source" "$( rigHeld "$rigState" )" "floor two "
rigWait --wait-continue --wait-timeout 0
rigAssert "held waits leave no temp file of the state" "$( rigLeftover )" "0"
rm -f "$rigWs/.local/agents/schedule/holding"

echo "-- an edit made while a round runs stays --"
rigRound(){ ## starts a continue round that waits on file one, and returns once it runs
	rigWait --wait-default --wait-timeout 0 --wait-source "file:$rigTmp/one.txt" --wait-source "file:$rigTmp/two.txt"
	rm -f "${rigState%/*}/work.$rigMember/.held"
	env -i "PATH=$PATH" "HOME=$rigTmp" "MMDAPP=$rigWs" "MDAT_DATA_ROOT=$rigTmp/data" "MDAT_SKILLSET_ROOT=$rigTmp/skills" "MDLT_ORIGIN=$MDLT_ORIGIN" MDAT_WAIT_REMIND=off \
		bash "$rigPackage/sh-scripts/DistroAgentsTools.fn.sh" --wait-for-input --team-member "$rigMember" --wait-session-id "$rigSession" --wait-continue --wait-timeout 60 --wait-poll-interval 1 > "$rigTmp/round" 2>&1 &
	rigRoundPid=$!
	rigTries=0
	while [ ! -f "${rigState%/*}/work.$rigMember/.held" ] && [ "$rigTries" -lt 100 ] ; do sleep 0.2 ; rigTries=$(( rigTries + 1 )) ; done
	sleep 2
}
rigRoundEnd(){
	echo "rig line $SECONDS" >> "$rigTmp/one.txt"
	wait "$rigRoundPid"
}
rigSessionIs rig-mid-edit
rigRound
rigWait --sources-drop --wait-source "file:$rigTmp/two.txt"
rigWait --sources-add --wait-source "file:$rigTmp/three.txt#ttl=30"
rigRoundEnd
rigAssert "a drop and an add made mid-round stay" "$( rigHeld "$rigState" )" "floor one three "
rigAssert "with the form the added source was given" "$( grep -c -x "ttl file:$rigTmp/three.txt 30" "$rigState" )" "1"
rigSessionIs rig-mid-reset
rigRound
rigWait --sources-reset
rigRoundEnd
rigAssert "a reset made mid-round stays" "$( rigHeld "$rigState" )" "floor "
rigAssert "and leaves the set to be filled again" "$( grep -c -x 'filled: true' "$rigState" )" "0"

echo "-- once reads a stored file from the stored floor --"
rigSessionIs rig-once-file
rigWait --wait-default --wait-timeout 0 --wait-source "file:$rigTmp/four.txt"
echo 'rig once line' >> "$rigTmp/four.txt"
rm -f "${rigState%/*}/probed"
rigBefore="$( cat "$rigState" "${rigState%/*}"/base.* | cksum )"
rigWait --wait-once --wait-timeout 0 --wait-source "file:$rigTmp/four.txt"
rigAssert "once brings what came since the stored floor" "$( rigHead )" "WAIT-RESULT: RECEIVED"
rigAssert "and changes nothing stored" "$( cat "$rigState" "${rigState%/*}"/base.* | cksum )" "$rigBefore"
rm -f "${rigState%/*}/probed"
rigWait --wait-continue --wait-timeout 0
rigAssert "so a continue returns it again" "$( rigHead )" "WAIT-RESULT: RECEIVED"

echo "-- a state that cannot be written is said --"
rigSessionIs rig-unwritten
mkdir -p "$rigTmp/bin-mv" && cp "$rigTmp/bin/curl" "$rigTmp/bin-mv/curl" || exit 1
printf '#!/bin/sh\ncase "$*" in */wait/state) exit 1 ;; esac\nexec /bin/mv "$@"\n' > "$rigTmp/bin-mv/mv" && chmod +x "$rigTmp/bin-mv/mv" || exit 1
rigBin="$rigTmp/bin-mv"
rigWait --wait-default --wait-timeout 0 --wait-source "file:$rigTmp/one.txt"
rigBin="$rigTmp/bin"
rigAssert "the call says it" "$( cat "$rigTmp/out" "$rigTmp/err" | grep -c 'could not be stored' | sed 's/^[1-9].*/said/' )" "said"
rigAssert "and leaves no temp file" "$( rigLeftover )" "0"

echo "-- an edit that cannot read its floor lets its lock go --"
rigSessionIs rig-lock
rigWait --sources-add --wait-source "file:$rigTmp/one.txt"
mkdir -p "$rigTmp/broken/myx" && cp -R "$rigPackage" "$rigTmp/broken/myx/" || exit 1
printf 'return 1\n' > "$rigTmp/broken/myx/myx.distro-agents/sh-lib/wait/AgentsTools.MemberWaitFloor.exec.include"
rigOrigin="$rigTmp/broken"
rigWait --sources-drop --wait-source "file:$rigTmp/one.txt"
rigOrigin="$MDLT_ORIGIN"
rigAssert "the drop fails" "$( rigHead )" ""
rigAssert "and holds no lock after" "$( find "$rigWs/.local/agents/locks" -name 'wait-state-rig-lock*' 2> /dev/null | wc -l | tr -d ' ' )" "0"

echo "-- an edit starts nothing only a wait needs --"
rigSessionIs rig-edit-cost
rigTrace="xtrace"
rigWait --sources-add --wait-source "file:$rigTmp/one.txt"
rigTrace=""
rigAssert "an add marks no run idle" "$( grep -c '+ AgentsToolsMemberWaitActivityIdle ' "$rigTmp/err" )" "0"
rigAssert "and reads no own post" "$( grep -c 'AgentsOwnPostsLast ' "$rigTmp/err" )" "0"

echo "-- one reader for all the asks and one for all the renderings of a store --"
rigSessionIs rig-readers
for rigName in rig-read-one rig-read-two ; do sed "s/^session-id: .*/session-id: rig-readers/" "$rigWs/.local/agents/pending/rig-set-ask.md" > "$rigWs/.local/agents/pending/$rigName.md" ; done
mkdir -p "$rigTmp/bin-awk" && cp "$rigTmp/bin/curl" "$rigTmp/bin-awk/curl" || exit 1
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "%s"\nexec "%s" "$@"\n' "$rigTmp/awk.log" "$( command -v awk )" > "$rigTmp/bin-awk/awk" && chmod +x "$rigTmp/bin-awk/awk" || exit 1
: > "$rigTmp/awk.log" ; rigBin="$rigTmp/bin-awk"
rigWait --wait-default --wait-timeout 0 --wait-source ask:rig-read-one --wait-source ask:rig-read-two --wait-source "dms:$rigMember" --wait-source "mentions:$rigMember"
rigBin="$rigTmp/bin"
rigAssert "the ask states are read" "$( grep -c 'AgentsWaitAskState' "$rigTmp/awk.log" | sed 's/^[1-9].*/read/' )" "read"
rigAssert "all of them by one process" "$( grep 'AgentsWaitAskState' "$rigTmp/awk.log" | grep -v -c 'rig-read-one.md.*rig-read-two.md' )" "0"
rigDmsIdx="" rigMentionIdx="" rigSrcIdx=0
for rigSrc in $( sed -n 's/^sources: //p' "$rigState" ) ; do
	rigSrcIdx=$(( rigSrcIdx + 1 ))
	case "$rigSrc" in dms:*) rigDmsIdx="$rigSrcIdx" ;; mentions:*) rigMentionIdx="$rigSrcIdx" ;; esac
done
rigAssert "and the newest of the complete rendering is read once, without the partial one" "$( grep -c 'AgentsWaitNewestTs' "$rigTmp/awk.log" ):$( grep 'AgentsWaitNewestTs' "$rigTmp/awk.log" | grep -c "now\.$rigMentionIdx" ):$( grep 'AgentsWaitNewestTs' "$rigTmp/awk.log" | grep -c "now\.$rigDmsIdx" )" "1:1:0"
rigAssert "both asks stay in the set" "$( sed -n 's/^sources: //p' "$rigState" | tr ' ' '\n' | grep -c '^ask:' )" "2"

echo "-- a session name keeps the TTL it was given --"
rigSessionIs rig-alias ; rigOwnThread="DRIGCONV01:100.000001"
rigWait --sources-add --wait-source 'slack:session-current#ttl=30'
rigOwnThread=""
rigAssert "the TTL is stored under the thread" "$( grep -c -x 'ttl slack:DRIGCONV01:100.000001:conversation 30' "$rigState" )" "1"

echo "-- an ask is marked shown once it is delivered --"
rigSessionIs rig-shown
sed -e "s/^session-id: .*/session-id: rig-other/" -e "s/^owner: .*/owner: keeper-rig/" -e "s/^address-to: .*/address-to: $rigMember/" "$rigWs/.local/agents/pending/rig-set-ask.md" > "$rigWs/.local/agents/pending/rig-to-me.md"
mkdir -p "$rigTmp/bin-ok" || exit 1
printf '#!/bin/sh\necho %s\n' "'{\"ok\":true,\"messages\":[],\"channels\":[],\"has_more\":false}'" > "$rigTmp/bin-ok/curl" && chmod +x "$rigTmp/bin-ok/curl" || exit 1
rigBin="$rigTmp/bin-ok"
rm -f "$rigWs/.local/agents/wait/asks-shown.$rigMember"
rigWait --wait-default --wait-timeout 0 --wait-since-utime 150 --wait-source "tagged:$rigMember"
rigAssert "a delivered ask is marked" "$( rigHead ):$( grep -c 'rig-to-me' "$rigWs/.local/agents/wait/asks-shown.$rigMember" 2> /dev/null )" "WAIT-RESULT: RECEIVED:1"
rigBin="$rigTmp/bin"

echo "-- an asking call's own read of an answer writes no second notice --"
rigAssert "the read is marked as the asker's own" "$( env -i "PATH=$PATH" "HOME=$rigTmp" "MMDAPP=$rigWs" "MDLT_ORIGIN=$MDLT_ORIGIN" "rigPackage=$rigPackage" bash -c '
	. "$rigPackage/sh-lib/harness/AgentsHarnessAskPending.decl.include" || exit 1
	DistroAgentsTools(){ echo "ESCALATION: $3 answered ${MDAT_ASK_ANSWER_TOLD:-unmarked}" ; }
	harnessAgent=magic-tester harnessScratch="$HOME/scratch"
	AgentsHarnessEscalationRead rig-id
' )" "ESCALATION: rig-id answered yes"

echo "-- the old names still edit --"
rigSessionIs rig-aliases
rigWait --wait-add --wait-source "file:$rigTmp/one.txt"
rigAssert "--wait-add" "$( rigHead )" "WAIT-RESULT: ADDED"
rigWait --wait-drop --wait-source "file:$rigTmp/one.txt"
rigAssert "--wait-drop" "$( rigHead )" "WAIT-RESULT: DROPPED"
rigWait --unwait "file:$rigTmp/one.txt"
rigAssert "--unwait" "$( rigHead )" "WAIT-RESULT: DROPPED"
rigWait --wait-close
rigAssert "--wait-close" "$( rigHead )" "WAIT-RESULT: CLOSED"
