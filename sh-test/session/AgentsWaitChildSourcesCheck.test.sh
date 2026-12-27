#!/usr/bin/env bash
## Behavioural check on a plain Wait of a session that started others, and on the stored wait once an ask closes: a plain Wait's default sources hold the session thread and, after it, the session thread of every child that still runs, one `slack:<thread>:conversation` each, a child the parent's index lists twice given once, a record that says its run started with no process behind it or that says it ended watched by no call, and a caller with no child keeping what it had (a chat-file kind session keeps `chat:<session>`).
## An open ask stays in the stored wait and is carried by a plain call, a closed ask leaves it (a withdrawn one at the close, one closed with a verdict after the one call that shows its closed note), a named source is added to the stored wait and a replace keeps an open ask only beside the new ones, a round with an arrival in hand reads every source it holds, a source inside its slow gap is not one never read, a read that outlasts the bound is detached and named in WAIT-NEVER-READ while the round goes on, and a closed ask's later reply reaches the asker from `replies:<session>` by the session floor.
## Offline: no comms reader, so each wait reads Slack itself; a Slack-shaped fake curl answers every read from the scenario folder, every workspace is a folder of this rig's own, and no model CLI is started.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
for rigSpawn in "$MDLT_ORIGIN/myx/myx.distro-agents"/sh-lib/*/AgentsTools.SpawnSandbox.decl.include ; do break ; done
rigMember="rig-member"
[ -f "$rigSpawn" ] || { echo "⛔ ERROR: the spawn include is not at the origin this workspace resolves: $rigSpawn -- refusing to report a result" >&2 ; exit 1 ; }
[ -x "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: the team tooling is not at the origin this workspace resolves: DistroAgentsTools.fn.sh -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || { echo "⛔ ERROR: the rig's process helper is missing from the package -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-blocking-stand-in.include.sh" || { echo "⛔ ERROR: the rig's blocking stand-in is missing from the package -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWaitChildSourcesCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigChildPids=""
rigEnd(){
	## every child of this check, and what it started, ended at once, and only while it is still that same process
	rigProcSignalWithChildren KILL $rigChildPids
	rm -rf -- "$rigTmp"
}
trap 'rigEnd' EXIT
mkdir -p "$rigTmp/bin" "$rigTmp/skills/$rigMember"
printf '%s\n' "$rigMember" > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/wait-own-post-replies.curl.stub.sh" "$rigTmp/bin/curl" || { echo "⛔ ERROR: the fake curl fixture is missing from the package -- refusing to report a result" >&2 ; exit 1 ; }
chmod +x "$rigTmp/bin/curl"
rigWaitPath="$rigTmp/bin:$PATH"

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
rigThisHost="$( hostname -s 2> /dev/null )" || rigThisHost="rig-host"

## ---- what a plain Wait of a session that started others defaults to ----
rigParent="rig-parent-0001"
rigParentThread="CRIGPAR01:100.000001"
mkdir -p "$rigTmp/kids/ws/.local/agents/children" "$rigTmp/kids/ws/.local/agents/spawned" "$rigTmp/kids/ws/.local/agents/sessions" "$rigTmp/kids/data"
rigChildRun(){ ## spawn id -- a process that runs as that spawn, by the one rule a run is recognised by; it blocks on a pipe this check holds, so it costs no wake-up a second
	rigBlockingStandIn "$1" || { echo "⛔ ERROR: the child run stand-in for $1 could not be started -- refusing to report a result" >&2 ; exit 1 ; }
	printf '%s\n' "$rigStandPid" > "$rigTmp/kids/$1.pid"
	rigChildPids="$rigChildPids $rigStandPid"
}
rigChildRecord(){ ## spawn id, session id, thread, status
	printf '%s\n' '---' "spawn-id: $1" "session-id: $2" "parent-spawn-id: $rigParent" "tracking-name: $2" "host: $rigThisHost" \
		"owner: $rigMember" "status: $4" "session-thread: $3" '---' | rigOwnerWs="$rigTmp/kids/ws" rigOwnerData="$rigTmp/kids/data" rigOwnerSpawnPut "$1" || { echo "⛔ ERROR: the spawn record of $1 could not be written by its owner -- refusing to report a result" >&2 ; exit 1 ; }
	mkdir -p "$rigTmp/kids/ws/.local/agents/sessions/$2/seats"
	printf '%s\n' "$1" > "$rigTmp/kids/ws/.local/agents/sessions/$2/seats/$rigMember"
}
rigDefaults(){ ## the default sources of a plain Wait in the children workspace
	env -i HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigTmp/kids/ws" MDAT_DATA_ROOT="$rigTmp/kids/data" MDAT_SKILLSET_ROOT="$rigTmp/skills" \
		MDLT_ORIGIN="$MDLT_ORIGIN" RIG_TMP="$rigTmp" MDAT_SESSION_THREAD="$rigParentThread" MDAT_SPAWN_SESSION_ID="$rigParent" \
		"${BASH:-bash}" -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.MemberWaitSourcesDefault.decl.include
			AgentsToolsMemberWaitSourcesDefault
		' 2> /dev/null
}

echo "-- the children a plain Wait watches --"
rigChildRecord rigchild0001 rig-kid-session-1 CRIGKID01:200.000001 spawn-started
rigChildRecord rigchild0001b rig-kid-session-1 CRIGKID01:200.000001 spawn-started
rigChildRecord rigchild0002 rig-kid-session-2 CRIGKID02:200.000002 spawn-started
rigChildRecord rigchild0003 rig-kid-session-3 CRIGKID03:200.000003 spawn-finished
rigChildRecord rigchild0004 rig-kid-session-4 CRIGKID04:200.000004 spawn-started
rigChildRun rigchild0001
rigChildRun rigchild0001b
rigChildRun rigchild0002
( . "$MDLT_ORIGIN/myx/myx.distro-agents"/sh-lib/*/AgentsTools.ChildrenIndex.decl.include ; . "$rigSpawn" ; AgentsToolsChildrenIndex "$rigTmp/kids/ws" ) > /dev/null 2>&1 \
	|| { echo "⛔ ERROR: the rig could not list the children it made -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "the parent's index lists one record a line"  "$( wc -l < "$rigTmp/kids/ws/.local/agents/children/$rigParent" | LC_ALL=C tr -d ' ' )" 5
rigAssert "a plain Wait watches the session and each running child once" "$( rigDefaults )" \
	"slack:$rigParentThread:conversation slack:CRIGKID01:200.000001:conversation slack:CRIGKID02:200.000002:conversation"
[ ! -f "$rigTmp/kids/rigchild0002.pid" ] || { IFS= read -r rigGonePid < "$rigTmp/kids/rigchild0002.pid" ; rigProcSignal KILL "$rigGonePid" 2> /dev/null || : ; wait "$rigGonePid" 2> /dev/null || : ; }
rigAssert "a child whose process is gone is no longer watched" "$( rigDefaults )" \
	"slack:$rigParentThread:conversation slack:CRIGKID01:200.000001:conversation"
: > "$rigTmp/kids/ws/.local/agents/children/$rigParent"
rigAssert "a session that started nobody keeps its session thread alone" "$( rigDefaults )" "slack:$rigParentThread:conversation"
mkdir -p "$rigTmp/kids/ws/.local/agents/sessions/$rigParent"
printf 'none\n' > "$rigTmp/kids/ws/.local/agents/sessions/$rigParent/root-session.kind"
rigAssert "a session on the chat-file kind keeps chat: alone, child or none" "$( rigDefaults )" "chat:$rigParent"
rm -f "$rigTmp/kids/ws/.local/agents/sessions/$rigParent/root-session.kind"

## ---- the stored wait, once a question it watches closes ----
rigSess="rig-wait-session"
rigChannel="DRIGASK01"
rigAskTs="500.000001"
rigNow="$( date +%s )"
mkdir -p "$rigTmp/asks/ws/.local/.agents" "$rigTmp/asks/ws/.local/agents/sessions/$rigSess" "$rigTmp/asks/ws/.local/agents/pending/closed" \
	"$rigTmp/asks/data/inboxes/$rigMember/incoming" "$rigTmp/asks/data/board/pending" "$rigTmp/asks"
printf 'SLACK_BOT_TOKEN=rig-bot-token-TEAM\nSLACK_USER_TOKEN=rig-user-token-RIG\n' > "$rigTmp/asks/ws/.local/.agents/$rigMember.agent.env"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=DRIGOWN01\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigTmp/asks/ws/.local/.agents/magic-team.agent.env"
( rigOwnerWs="$rigTmp/asks/ws" rigOwnerData="$rigTmp/asks/data" rigOwnerSessionThreadSet "$rigSess" "$rigParentThread" ) || { echo "⛔ ERROR: the session thread could not be written by its owner -- refusing to report a result" >&2 ; exit 1 ; }
: > "$rigTmp/asks/launch.marker"
touch -t "$( date -r "$(( rigNow - 300 ))" +%Y%m%d%H%M.%S 2> /dev/null || date -d "@$(( rigNow - 300 ))" +%Y%m%d%H%M.%S )" "$rigTmp/asks/launch.marker"
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGASKED","text":"rig question"}],"has_more":false}\n' "$rigAskTs" \
	> "$rigTmp/asks/replies.$rigChannel.$rigAskTs.json"
: > "$rigTmp/asks/api.log"
rigAskRecord(){ ## pending id
	printf '%s\n' '---' 'status: reply-pending' "owner: $rigMember" "host: $rigThisHost" "session-id: $rigSess" 'kind: question' \
		'address-to: human-owner' "channel: $rigChannel" "question-ts: $rigAskTs" "thread-ts: $rigAskTs" \
		'addressees: URIGHUMAN1' 'asked-at: 2026-01-01 00:00 +0000' '---' '' '# Question asked' '' "rig question $1" \
		> "$rigTmp/asks/ws/.local/agents/pending/$1.md"
}
rigWaitEcho(){ ## output basename, then the operation's arguments after the member
	local waitPid waitWatch
	env -i "PATH=$rigWaitPath" "RIG_SCENARIO=$rigTmp/asks" "HOME=$rigTmp" "MMDAPP=$rigTmp/asks/ws" "MDAT_DATA_ROOT=$rigTmp/asks/data" \
		"MDAT_SKILLSET_ROOT=$rigTmp/skills" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SESSION_ID=$rigSess" "RIG_TMP=$rigTmp" \
		"MDAT_SPAWN_LAUNCH_MARKER=$rigTmp/asks/launch.marker" "MDAT_WAIT_POLL_SECONDS=${rigPollSeconds-1}" MDAT_WAIT_SETTLE_SECONDS=1 MDAT_WAIT_REMIND=off MDAT_COMMS_READER=off \
		"$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --wait-for-input --team-member "$rigMember" "${@:2}" > "$rigTmp/asks/$1.out" 2> "$rigTmp/asks/$1.err" &
	waitPid=$!
	( waitLeft=60 ; while [ "$waitLeft" -gt 0 ] ; do kill -0 "$waitPid" 2> /dev/null || exit 0 ; sleep 1 ; waitLeft=$(( waitLeft - 1 )) ; done
	printf 'rig: the wait did not return within 60s, and was killed\n' >> "$rigTmp/asks/$1.err" ; kill -TERM "$waitPid" 2> /dev/null ; sleep 2 ; kill -KILL "$waitPid" 2> /dev/null ) &
	waitWatch=$!
	wait "$waitPid" 2> /dev/null
	## The watchdog ends by itself within a second of the wait: a TERM would end it and leave its running sleep behind the check.
	wait "$waitWatch" 2> /dev/null || :
}
rigWatch(){ ## call name -- the sources that call resolved
	[ -f "$rigTmp/asks/$1.out" ] || { printf 'no-output' ; return 0 ; }
	sed -n 's/^# sources: //p' "$rigTmp/asks/$1.out"
}
rigHolds(){ ## call name, text -- yes or no, in that call's output
	[ -f "$rigTmp/asks/$1.out" ] || { printf 'no-output' ; return 0 ; }
	case "$( < "$rigTmp/asks/$1.out" )" in *"$2"*) printf yes ;; *) printf no ;; esac
}
rigStored(){ ## the sources the stored wait holds
	[ -f "$rigTmp/asks/ws/.local/agents/sessions/$rigSess/wait/state" ] || { printf 'no-state' ; return 0 ; }
	sed -n 's/^sources: //p' "$rigTmp/asks/ws/.local/agents/sessions/$rigSess/wait/state"
}
rigNeverRead(){ ## call name -- none|named, the sources that call could not read
	[ -f "$rigTmp/asks/$1.out" ] || { printf "no-output" ; return 0 ; }
	case "$( sed -n 's/^WAIT-NEVER-READ: //p' "$rigTmp/asks/$1.out" )" in '') printf none ;; *) printf named ;; esac
}
rigSettle(){ ## pending id, reason, extra flag -- closes the record the way its asker does
	env -i "PATH=$rigWaitPath" "RIG_SCENARIO=$rigTmp/asks" "HOME=$rigTmp" "MMDAPP=$rigTmp/asks/ws" "MDAT_DATA_ROOT=$rigTmp/asks/data" \
		"MDAT_SKILLSET_ROOT=$rigTmp/skills" "MDLT_ORIGIN=$MDLT_ORIGIN" "MDAT_SESSION_ID=$rigSess" "MDAT_SPAWN_AGENT=$rigMember" MDAT_COMMS_READER=off \
		"$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --settle-pending-reply --team-member "$rigMember" "$1" --reason "$2" $3 2>&1
}

echo "-- a question in the stored wait, while it is open --"
rigAskRecord rig-ask-open
rigWaitEcho add-open --sources-add --wait-session-id "$rigSess" --wait-source "ask:rig-ask-open" > /dev/null 2>&1
rigAssert "an added source is in the stored wait"        "$( rigStored | LC_ALL=C tr ' ' '\n' | grep -c -x -F "ask:rig-ask-open" )" 1

echo "-- a question its asker withdraws, with no verdict --"
rigAskRecord rig-ask-withdrawn
rigWaitEcho add-withdrawn --sources-add --wait-session-id "$rigSess" --wait-source "ask:rig-ask-withdrawn" > /dev/null 2>&1
rigAssert "the question is in the stored wait"           "$( rigStored | LC_ALL=C tr ' ' '\n' | grep -c -x -F "ask:rig-ask-withdrawn" )" 1
rigAssert "its asker withdraws it"                       "$( rigSettle rig-ask-withdrawn 'the rig no longer needs it' --withdraw | grep -c '^WITHDRAWN ' )" 1
rigAssert "the record is closed"                         "$( sed -n 's/^status: //p' "$rigTmp/asks/ws/.local/agents/pending/closed/rig-ask-withdrawn.md" )" withdrawn
rigAssert "the closed question has left the stored wait" "$( rigStored | LC_ALL=C tr ' ' '\n' | grep -c -x -F "ask:rig-ask-withdrawn" )" 0
rigWaitEcho after-withdraw --wait-default --wait-session-id "$rigSess" --wait-timeout 0 --wait-source "file:$rigTmp/asks/none"
rigAssert "and no plain call carries it"                 "$( rigWatch after-withdraw | LC_ALL=C tr ' ' '\n' | grep -c -x -F "ask:rig-ask-withdrawn" )" 0
rigAssert "an open question is carried by the same call"  "$( rigWatch after-withdraw | LC_ALL=C tr ' ' '\n' | grep -c -x -F "ask:rig-ask-open" )" 1
rigAssert "and stays in the stored wait"                 "$( rigStored | LC_ALL=C tr ' ' '\n' | grep -c -x -F "ask:rig-ask-open" )" 1

echo "-- a question closed with a verdict, by a readback --"
rigAskRecord rig-ask-readback
rigWaitEcho add-readback --sources-add --wait-session-id "$rigSess" --wait-source "ask:rig-ask-readback" > /dev/null 2>&1
rigAssert "its asker settles it by readback"             "$( rigSettle rig-ask-readback 'the rig read back its understanding' '' | grep -c '^SETTLED ' )" 1
rigAssert "the record is closed"                         "$( sed -n 's/^status: //p' "$rigTmp/asks/ws/.local/agents/pending/closed/rig-ask-readback.md" )" reply-received
rigWaitEcho after-readback --wait-default --wait-session-id "$rigSess" --wait-timeout 0 --wait-source "file:$rigTmp/asks/none"
rigAssert "the call that shows the closed note holds it" "$( rigWatch after-readback | LC_ALL=C tr ' ' '\n' | grep -c -x -F "ask:rig-ask-readback" )" 1
rigAssert "and the closed note is shown there"           "$( rigHolds after-readback 'is closed: reply-received' )" yes
rigAssert "the note shown once is marked"                "$( [ -f "$rigTmp/asks/ws/.local/agents/pending/closed/rig-ask-readback.closed-delivered" ] && printf yes || printf no )" yes
rigWaitEcho after-readback-again --wait-default --wait-session-id "$rigSess" --wait-timeout 0 --wait-source "file:$rigTmp/asks/none"
rigAssert "the call after carries it no more"            "$( rigWatch after-readback-again | LC_ALL=C tr ' ' '\n' | grep -c -x -F "ask:rig-ask-readback" )" 0
rigAssert "and the stored wait no longer lists it"       "$( rigStored | LC_ALL=C tr ' ' '\n' | grep -c -x -F "ask:rig-ask-readback" )" 0
echo "-- a named source is added to the stored wait, a replace drops it --"
: > "$rigTmp/asks/two.txt"
rigThreadTs="$(( rigNow - 1200 )).000003"
rigWaitEcho named-thread --wait-default --wait-session-id "$rigSess" --wait-timeout 0 \
	--wait-source "file:$rigTmp/asks/none" --wait-source "slack:$rigChannel:$rigThreadTs:conversation" > /dev/null 2>&1
rigAssert "a named source is in the stored wait"         "$( rigStored | LC_ALL=C tr ' ' '\n' | grep -c -x -F "file:$rigTmp/asks/none" )" 1
rigWaitEcho named-other --wait-default --wait-session-id "$rigSess" --wait-timeout 0 --wait-source "file:$rigTmp/asks/two.txt" > /dev/null 2>&1
rigAssert "a named call keeps what the set held"            "$( rigStored | LC_ALL=C tr ' ' '\n' | grep -c -x -F "file:$rigTmp/asks/none" )" 1
rigAssert "and the thread it did not name stays"         "$( rigStored | LC_ALL=C tr ' ' '\n' | grep -c -x -F "slack:$rigChannel:$rigThreadTs:conversation" )" 1
rigAssert "the source it named is in the set"           "$( rigStored | LC_ALL=C tr ' ' '\n' | grep -c -x -F "file:$rigTmp/asks/two.txt" )" 1
rigAssert "an open ask stays through a named call"        "$( rigStored | LC_ALL=C tr ' ' '\n' | grep -c -x -F "ask:rig-ask-open" )" 1
rigWaitEcho replaced --wait-replace --wait-session-id "$rigSess" --wait-timeout 0 --wait-source "file:$rigTmp/asks/two.txt" > /dev/null 2>&1
rigAssert "a replace drops the earlier source"      "$( rigStored | LC_ALL=C tr ' ' '\n' | grep -c -x -F "file:$rigTmp/asks/none" )" 0
rigAssert "and keeps the open ask"                  "$( rigStored | LC_ALL=C tr ' ' '\n' | grep -c -x -F "ask:rig-ask-open" )" 1
rigSettle rig-ask-open "the rig closed its open question by readback" "" > /dev/null 2>&1
echo "-- a round reads every source it holds --"
rigManySources="--wait-source file:$rigTmp/asks/arrive.txt"
rigManyI=1
while [ "$rigManyI" -le 20 ] ; do
	printf 'rig quiet %s\n' "$rigManyI" > "$rigTmp/asks/many.$rigManyI.txt"
	rigManySources="$rigManySources --wait-source file:$rigTmp/asks/many.$rigManyI.txt"
	rigManyI=$(( rigManyI + 1 ))
done
printf 'rig before\n' > "$rigTmp/asks/arrive.txt"
## shellcheck disable=SC2086 -- the sources are the one argument list the call takes
rigWaitEcho many-first --wait-default --wait-session-id "$rigSess" --wait-timeout 0 $rigManySources > /dev/null 2>&1
rigAssert "a closed ask is not stored by a named call"   "$( rigStored | LC_ALL=C tr ' ' '\n' | grep -c -x -F "ask:rig-ask-open" )" 0
printf 'rig arrived now\n' > "$rigTmp/asks/arrive.txt"
rigAssert "the call returned on the arrival"                 "$( sed -n 's/^WAIT-RESULT: //p' "$rigTmp/asks/many-first.out" )" RECEIVED
rigAssert "a round with an arrival in hand reads every source it holds" "$( rigNeverRead many-first )" none

echo "-- a source inside its slow gap is not one never read --"
rigQuietSource="slack:$rigChannel:$(( rigNow - 600 )).000002:conversation"
## Probed a moment ago by the clock of this row, not of the check's start: the rows before take minutes, and a mark that old is past its gap.
printf '%s\t%s\n' "$rigQuietSource" "$(( $( date +%s ) - 1 ))" >> "$rigTmp/asks/ws/.local/agents/sessions/$rigSess/wait/probed"
rigPollSeconds="" rigWaitEcho gap-skipped --wait-default --wait-session-id "$rigSess" --wait-timeout 5 --wait-source-ttl 2 \
	--wait-source "$rigQuietSource" > /dev/null 2>&1
rigAssert "a source the slow gap skipped was read within its gap" "$( rigNeverRead gap-skipped )" none

echo "-- a read that outlasts the bound is detached, and the round reads on --"
## Two fresh threads with no probed mark, so no gap skips either: the first is read slowly, the second, after it in byte order, at once.
rigSlowSource="slack:$rigChannel:$(( rigNow - 600 )).000004:conversation"
rigAfterSource="slack:$rigChannel:$(( rigNow - 600 )).000005:conversation"
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGASKED","text":"rig thread after the slow one"}],"has_more":false}\n' "$(( rigNow - 600 )).000005" \
	> "$rigTmp/asks/replies.$rigChannel.$(( rigNow - 600 )).000005.json"
mkdir -p "$rigTmp/slowbin"
cat > "$rigTmp/slowbin/curl" <<'RIGSLOW'
#!/usr/bin/env bash
## The fake curl, slowed: a read of a thread whose ts ends .000004 holds while slow.hold stands, at most 45 s.
for slowArg in "$@" ; do
	case "$slowArg" in
		ts@*)
			slowTs="" ; { IFS= read -r slowTs || : ; } 2> /dev/null < "${slowArg#ts@}"
			case "$slowTs" in *.000004) ;; *) continue ;; esac
			: > "$RIG_SCENARIO/slow.seen"
			slowLeft=45
			while [ -f "$RIG_SCENARIO/slow.hold" ] && [ "$slowLeft" -gt 0 ] ; do sleep 1 ; slowLeft=$(( slowLeft - 1 )) ; done
			: > "$RIG_SCENARIO/slow.done"
		;;
	esac
done
exec "$RIG_TMP/bin/curl" "$@"
RIGSLOW
chmod +x "$rigTmp/slowbin/curl"
: > "$rigTmp/asks/slow.hold"
rigWaitPath="$rigTmp/slowbin:$rigWaitPath" rigWaitEcho slow-detached --wait-default --wait-session-id "$rigSess" --wait-timeout 10 \
	--wait-source "$rigSlowSource" --wait-source "$rigAfterSource" > /dev/null 2>&1
rigSlowNever=" $( sed -n 's/^WAIT-NEVER-READ: //p' "$rigTmp/asks/slow-detached.out" ) "
rigAssert "the slow read was reached, not skipped inside a gap" "$( [ -f "$rigTmp/asks/slow.seen" ] && printf yes || printf no )" yes
rigAssert "the call returned while the slow read still held"    "$( [ -f "$rigTmp/asks/slow.done" ] && printf no || printf yes )" yes
rigAssert "the detached probe is named in the header"           "$( rigHolds slow-detached "($rigSlowSource) is still running" )" yes
rigAssert "and its source is named never read"                  "$( case "$rigSlowNever" in (*"[$rigSlowSource]"*) printf named ;; (*) printf none ;; esac )" named
rigAssert "the round went on and read the source after it"      "$( rigWatch slow-detached | LC_ALL=C tr ' ' '\n' | grep -c -x -F "$rigAfterSource" ):$( case "$rigSlowNever" in (*"[$rigAfterSource]"*) printf named ;; (*) printf none ;; esac )" 1:none
## The detached probe ends once its hold is gone: the rig waits for that, so nothing of it outlives the row.
rm -f "$rigTmp/asks/slow.hold"
rigSlowLeft=15
while [ ! -f "$rigTmp/asks/slow.done" ] && [ "$rigSlowLeft" -gt 0 ] ; do sleep 1 ; rigSlowLeft=$(( rigSlowLeft - 1 )) ; done

echo "-- a closed ask's later reply reaches the asker by the session floor --"
rigFloorPostTs="$(( rigNow - 120 )).000001"
## The thread cache holds the thread as earlier calls read it, and a zero-bound call takes what it holds: emptied, so this call reads it.
rm -rf -- "$rigTmp/asks/ws/.local/cache/comms"
printf '%s\n' "$rigChannel:$rigAskTs $rigFloorPostTs URIGHUMAN1 $rigFloorPostTs - 0 - 0" \
	> "$rigTmp/asks/ws/.local/agents/sessions/$rigSess/last-own-post"
printf '{"ok":true,"messages":[{"ts":"%s","user":"URIGHUMAN1","text":"rig later reply in the closed thread"}],"has_more":false}\n' "$(( rigNow - 60 )).000002" \
	> "$rigTmp/asks/replies.$rigChannel.$rigAskTs.json"
rigWaitEcho after-closed-reply --wait-default --wait-session-id "$rigSess" --wait-timeout 0 --wait-source "file:$rigTmp/asks/none"
rigAssert "the closed ask is gone from the stored wait"   "$( rigStored | LC_ALL=C tr ' ' '\n' | grep -c -x -F "ask:rig-ask-readback" )" 0
rigAssert "the session floor carries the replies source"   "$( rigWatch after-closed-reply | LC_ALL=C tr ' ' '\n' | grep -c -x -F "replies:$rigSess" )" 1
rigAssert "and the later reply reaches the asker by it"    "$( rigHolds after-closed-reply 'rig later reply in the closed thread' )" yes
if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ WAIT CHILD SOURCES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'WAIT_CHILD_SOURCES: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
