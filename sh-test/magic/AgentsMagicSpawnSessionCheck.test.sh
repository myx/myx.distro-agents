#!/usr/bin/env bash
## --spawn-session: roster, routine selector, partitioned runs, their agent-less parent and the limit. Offline (MAGIC.md).
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTest="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
ls "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/spawn-brief.document.format.md > /dev/null || rigRefuse "the brief template is not in the package"

## An unwaited spawn leaves a detached control thread: it is ended before the tree is removed.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMagicSpawnSessionCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
## A filled sandbox input/ loses its write bits, so they are restored before any removal.
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigSkills="$rigTmp/skills"
rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin" "$rigSkills/magic-team" \
	"$rigSkills/rig-member-a" "$rigSkills/rig-member-b" "$rigData/board"

cp "$rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: $rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"

## Each member's console records its context under that member's name, so two spawns of one call keep both.
printf '%s\n' '#!/usr/bin/env bash' \
	'## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER, takes MDAT_SPAWN_PARTICIPANTS and records the context.' \
	'## It hands back, so the proxy never retries it and overwrites the brief it recorded.' \
	'cat > "$RIG_SCENARIO/brief.$MDAT_SPAWN_AGENT"' \
	'printf "📦 PostHandback\n"' \
	'printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"' > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"

## basic.md is what a send validates a member by, armed.md what the brief preparer requires.
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/rig-member-a/rig-member-a.basic.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/rig-member-b/rig-member-b.basic.md"
printf '# rig armed\n' > "$rigSkills/rig-member-a/rig-member-a.armed.md"
printf '# rig armed\n' > "$rigSkills/rig-member-b/rig-member-b.armed.md"
## The default routine has real executors, so every scenario that resolves it passes its contract check.
printf -- '---\nexecutors: magic-coordinator\nmaintainers: magic-coordinator, magic-librarian\ninvitees: magic-team\nrequires-session-kind: coworking\n---\n# rig coworking routine fixture\n' \
	> "$rigSkills/magic-team/magic-team.coworking.routine.md"
## A routine whose own executors is a single real member -- the no-positional-members roster case.
printf -- '---\nexecutors: rig-member-a\nmaintainers: rig-member-a\nrequires-session-kind: standalone\n---\n# rig solo routine fixture\n' \
	> "$rigSkills/rig-member-a/rig-member-a.solo.routine.md"
## A routine whose own executors is the "any member" shorthand -- refused, not spawned.
printf -- '---\nexecutors: magic-team\nmaintainers: magic-coordinator\nrequires-session-kind: standalone\n---\n# rig wildcard routine fixture\n' \
	> "$rigSkills/rig-member-a/rig-member-a.wildcard.routine.md"
## A routine whose own executors is prose -- refused the same way.
printf -- '---\nexecutors: the coordinator and friends\nmaintainers: magic-coordinator\nrequires-session-kind: standalone\n---\n# rig prose routine fixture\n' \
	> "$rigSkills/rig-member-a/rig-member-a.prose.routine.md"

rigRun(){ ## stdin content, then --spawn-session args... -- a last word RIG_CALLER_ENV runs it as magic-coordinator in session rig-caller-session
	local rigStdin="$1" rigCaller=() ; shift
	if [ "${!#}" = RIG_CALLER_ENV ] ; then
		rigCaller=( MDAT_SPAWN_AGENT=magic-coordinator MDAT_SESSION_ID=rig-caller-session )
		set -- "${@:1:$(( $# - 1 ))}"
	fi
	env -i ${rigCaller[@]+"${rigCaller[@]}"} MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_TMP="$rigTmp" RIG_FN="$rigTool" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" --spawn-session "$@"
		' rig-run-wrapper "$@" <<< "$rigStdin" 2>&1
}

## Only the spawned console's write is asynchronous: waited for up to 10 seconds.
rigWaitFor(){ ## file
	local rigLeft=10
	while [ ! -s "$1" ] && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
	[ -s "$1" ]
}

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigThreadOf(){ ## session -- the thread the store's own reader answers for it, never a path this check predicts
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="/usr/bin:/bin" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash -c '. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SessionStore.decl.include || exit 1
AgentsToolsSessionStore "$1"' rig "$1"
}

## Posting succeeds, so a spawn is never also blocked on Slack config.
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"

echo "-- explicit members: one session each, under one agent-less parent --"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default rig-member-a rig-member-b )"
rigSessionId="$( printf '%s\n' "$rigOut" | awk -F= '$1 == "SESSION_ID" { print $2 ; }' )"
rigAssert "a session id is reported"                     "$( [ -n "$rigSessionId" ] && echo yes || echo no )" yes
rigAssert "the routine is named"                         "$( printf '%s\n' "$rigOut" | grep -c -x -F 'ROUTINE=magic-team.coworking.routine.md' )" 1
rigAssert "both members are named, in order"             "$( printf '%s\n' "$rigOut" | grep -c -x -F 'MEMBERS=rig-member-a rig-member-b' )" 1
rigWaitFor "$rigTmp/brief.rig-member-a" || rigRefuse "rig-member-a's own console never received a context: $( printf '%s\n' "$rigOut" | grep ERROR | sed -n 1p )"
rigWaitFor "$rigTmp/brief.rig-member-b" || rigRefuse "rig-member-b's own console never received a context"
rigAssert "member a's own brief names its own duty file"  "$( grep -c -x -F 'read-and-obey: read rig-member-a.armed.md and magic-team.coworking.routine.md through the skillset reader, in full, before you act. Obey them.' "$rigTmp/brief.rig-member-a" )" 1
rigAssert "member b's own brief names its own duty file"  "$( grep -c -x -F 'read-and-obey: read rig-member-b.armed.md and magic-team.coworking.routine.md through the skillset reader, in full, before you act. Obey them.' "$rigTmp/brief.rig-member-b" )" 1
rigAssert "member a's own brief names the armed.md sections" "$( grep -c -x -F 'Read these two sections of magic-team/magic-team.armed.md with section and not the whole file:' "$rigTmp/brief.rig-member-a" )$( grep -c -x -F -- '- {name: magic-team, file: magic-team.armed.md, section: Nothing stops on its own: log, escalate, resolve|Every message is addressed, tagged, and sent on a real channel}' "$rigTmp/brief.rig-member-a" )" 11
rigAssert "member b's own brief names the armed.md sections" "$( grep -c -x -F 'Read these two sections of magic-team/magic-team.armed.md with section and not the whole file:' "$rigTmp/brief.rig-member-b" )$( grep -c -x -F -- '- {name: magic-team, file: magic-team.armed.md, section: Nothing stops on its own: log, escalate, resolve|Every message is addressed, tagged, and sent on a real channel}' "$rigTmp/brief.rig-member-b" )" 11
rigAssert "member a's own brief ends its block with the handback line" "$( grep -c -x -F 'When done, hand back and Wait until dismissed.' "$rigTmp/brief.rig-member-a" )" 1
rigAssert "member b's own brief ends its block with the handback line" "$( grep -c -x -F 'When done, hand back and Wait until dismissed.' "$rigTmp/brief.rig-member-b" )" 1
rigAssert "both spawns name the agent-less parent as their parent session" \
	"$( grep -l -x -F "parent-session-id: $rigSessionId" "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | grep -c . )" 2
rigAssert "and each is a session of its own, none the parent's" \
	"$( sed -n 's/^session-id: //p' $( grep -l -x -F "parent-session-id: $rigSessionId" "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null ) | LC_ALL=C grep -v -x -F "$rigSessionId" | LC_ALL=C sort -u | grep -c . )" 2
rigAssert "both children report to the agent-less parent" \
	"$( grep -l -x -F "reports-to: $rigSessionId" $( grep -l -x -F "parent-session-id: $rigSessionId" "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null ) 2> /dev/null | grep -c . )" 2
rigAssert "a caller with no member: the parent reports to the person at the console" \
	"$( grep -c '^reports-to: user-' "$rigWs/.local/agents/spawned/$rigSessionId/$rigSessionId.spawn.md" 2> /dev/null )" 1
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"

echo "-- the agent-less parent owns the run as its caller: the children report to the caller, in the caller's thread --"
rm -f "$rigTmp/brief.rig-member-a" "$rigTmp/brief.rig-member-b"
mkdir -p "$rigSkills/magic-coordinator"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"
( rigOwnerSessionThreadSet rig-caller-session CRIG00001:1700000000.000500 ) || rigRefuse "the caller's session thread was not written"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default rig-member-a rig-member-b RIG_CALLER_ENV )"
rigSessionId="$( printf '%s\n' "$rigOut" | awk -F= '$1 == "SESSION_ID" { print $2 ; }' )"
rigWaitFor "$rigTmp/brief.rig-member-a" || rigRefuse "rig-member-a's own console never received a context: $( printf '%s\n' "$rigOut" | grep ERROR | sed -n 1p )"
rigWaitFor "$rigTmp/brief.rig-member-b" || rigRefuse "rig-member-b's own console never received a context"
rigAssert "each child reports to the agent-less parent" \
	"$( grep -l -x -F "reports-to: $rigSessionId" $( grep -l -x -F "parent-session-id: $rigSessionId" "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null ) 2> /dev/null | grep -c . )" 2
rigAssert "and each child's route goes one hop on, to the caller's session and member" \
	"$( for rigKid in $( grep -l -x -F "parent-session-id: $rigSessionId" "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null ) ; do env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SpawnSandbox.decl.include || exit 1 ; . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/member/AgentsTools.RunRoute.decl.include || exit 1 ; AgentsToolsRunRoute "$1"' rig "$rigKid" ; done | LC_ALL=C sort -u )" "rig-caller-session:magic-coordinator"
## Read by AgentsToolsSessionStore: the store's file first, else the record's session-thread header.
rigAssert "the parent's thread is the caller's, so a child's session-parent is that thread" \
	"$( rigThreadOf "$rigSessionId" ):$( grep -l -x -F 'parent-thread: CRIG00001:1700000000.000500' "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | grep -c . )" "CRIG00001:1700000000.000500:2"
rigParentRecord="$rigWs/.local/agents/spawned/$rigSessionId/$rigSessionId.spawn.md"
rigLeft=10 ; while [ ! -s "$rigParentRecord" ] && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "the parent's own record: the caller is its owner, and it reports where the caller is" \
	"$( grep -c -x -e 'owner: magic-coordinator' -e 'reports-to: rig-caller-session:magic-coordinator' -e 'agent-less: true' "$rigParentRecord" 2> /dev/null )" 3
rigAssert "it names its children, its watcher's pid and its host, and names what its session is with its short id" \
	"$( grep -c -x -F "children: $( printf '%s\n' "$rigOut" | sed -n 's/^CHILDREN=//p' )" "$rigParentRecord" ) $( LC_ALL=C grep -c -E '^run-process: [0-9]+ ' "$rigParentRecord" ) $( grep -c -x -F "host: $( hostname -s 2> /dev/null || echo unknown )" "$rigParentRecord" ) $( grep -c -F "session-comment: non-agent parent of magic-team.coworking.routine.md (" "$rigParentRecord" )" "1 1 1 1"
rigAssert "its row's name carries the session's own short id, and says what the session is since no name was given" \
	"$( sed -n 's/^session-comment: //p' "$rigParentRecord" | sed -n 1p )" \
	"non-agent parent of magic-team.coworking.routine.md (${rigSessionId:0:8}): coworking"
rigAssert "each member row of it carries that same short id and identifying part, so the parent and its runs read as one session" \
	"$( LC_ALL=C grep -h '^session-comment: ' "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | grep -c -x -F -e "session-comment: rig-member-a, coworking (${rigSessionId:0:8}): coworking" -e "session-comment: rig-member-b, coworking (${rigSessionId:0:8}): coworking" )" "2"
rigLeft=30 ; while grep -q -x -F 'status: spawn-started' "$rigParentRecord" 2> /dev/null && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
## A notice may be collected for some seconds before it is posted.
rigLeft=20 ; while ! grep -q -F 'agent-less parent: all spawned sessions are done' "$rigTmp/bodies" 2> /dev/null && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "the watcher closes it when the last child closes, and its line in the caller's thread names each child and its outcome" \
	"$( sed -n 's/^status: //p' "$rigParentRecord" ) $( for rigChild in $( printf '%s\n' "$rigOut" | sed -n 's/^CHILDREN=//p' ) ; do grep -c -F "$rigChild rig-member-" "$rigTmp/bodies" 2> /dev/null ; done | LC_ALL=C tr '\n' ' ' )$( grep -c -F 'agent-less parent: all spawned sessions are done (succeeded): ' "$rigTmp/bodies" 2> /dev/null )" "spawn-succeeded 1 1 1"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions/rig-caller-session"

echo "-- a caller with no member and --parent-member: the agent-less parent stands for that member --"
rm -f "$rigTmp/brief.rig-member-a" "$rigTmp/brief.rig-member-b"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --parent-member magic-coordinator rig-member-a rig-member-b )"
rigSessionId="$( printf '%s\n' "$rigOut" | awk -F= '$1 == "SESSION_ID" { print $2 ; }' )"
[ -n "$rigSessionId" ] || rigRefuse "the call with --parent-member gave no session id: $( printf '%s\n' "$rigOut" | grep ERROR | sed -n 1p )"
rigWaitFor "$rigTmp/brief.rig-member-a" || rigRefuse "rig-member-a's own console never received a context: $( printf '%s\n' "$rigOut" | grep ERROR | sed -n 1p )"
rigWaitFor "$rigTmp/brief.rig-member-b" || rigRefuse "rig-member-b's own console never received a context"
rigParentRecord="$rigWs/.local/agents/spawned/$rigSessionId/$rigSessionId.spawn.md"
rigLeft=10 ; while [ ! -s "$rigParentRecord" ] && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "the parent's record: the named member is its owner and parent-member, and it reports to that member" \
	"$( grep -c -x -e 'owner: magic-coordinator' -e 'parent-member: magic-coordinator' -e 'reports-to: magic-coordinator' -e 'agent-less: true' "$rigParentRecord" 2> /dev/null )" 4
rigAssert "the caller's console account is not its address" "$( grep -c '^reports-to: user-' "$rigParentRecord" 2> /dev/null )" 0
rigAssert "both children carry the parent-member" \
	"$( for rigChildRecord in $( grep -l -x -F "parent-session-id: $rigSessionId" "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null ) ; do grep -c -x -F 'parent-member: magic-coordinator' "$rigChildRecord" ; done | awk '{ n += $1 ; } END { print n + 0 ; }' )" 2
rigAssert "each child's route goes one hop to the parent-member" \
	"$( for rigKid in $( grep -l -x -F "parent-session-id: $rigSessionId" "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null ) ; do env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SpawnSandbox.decl.include || exit 1 ; . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/member/AgentsTools.RunRoute.decl.include || exit 1 ; AgentsToolsRunRoute "$1"' rig "$rigKid" ; done | LC_ALL=C sort -u )" "magic-coordinator"
rigLeft=30 ; while grep -q -x -F 'status: spawn-started' "$rigParentRecord" 2> /dev/null && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"

echo "-- a start that fails partway: the parent watches the children already started, and the error names them --"
rm -f "$rigTmp/brief.rig-member-a"
mkdir -p "$rigSkills/rig-member-c" && printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/rig-member-c/rig-member-c.basic.md"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default rig-member-a rig-member-c )" ; rigRc=$?
rigWaitFor "$rigTmp/brief.rig-member-a" || rigRefuse "rig-member-a's own console never received a context: $( printf '%s\n' "$rigOut" | grep ERROR | sed -n 1p )"
rigParentRecord="$( grep -l -x -F 'agent-less: true' "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | sed -n 1p )"
rigChild="$( sed -n 's/^children: //p' "$rigParentRecord" 2> /dev/null )"
rigAssert "the call fails, its parent record names the one child started, and the error names it too" \
	"$rigRc $( printf '%s\n' "$rigChild" | awk '{ print NF ; }' ) $( printf '%s\n' "$rigOut" | grep -c -F -- "watches the children already started, and closes over them: $rigChild" ) $( LC_ALL=C grep -c -E '^run-process: [0-9]+ ' "$rigParentRecord" 2> /dev/null )" "1 1 1 1"
rigLeft=30 ; while grep -q -x -F 'status: spawn-started' "$rigParentRecord" 2> /dev/null && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "and its watcher closes it over that child, failed, the failed start kept" "$( sed -n 's/^status: //p' "$rigParentRecord" ) $( sed -n 's/^start-failed: //p' "$rigParentRecord" )" "spawn-failed rig-member-c"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned" "$rigSkills/rig-member-c"

echo "-- an orphaned parent, a caller gone, and the coordinator's thread: read by the functions themselves --"
rigFn(){ ## function and its arguments -- run against the rig workspace, the session includes loaded
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
		bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ; . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.SpawnSandbox.decl.include || exit 1 ; . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.ReviewFlow.decl.include || exit 1 ; . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/AgentsTools.ReviewFlowToolsSpawnParentThread.decl.include || exit 1 ; . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnSessionParent.decl.include || exit 1 ; . "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/member/AgentsTools.RunRoute.decl.include || exit 1 ; "$@"' rig "$@"
}
rigRecordAt(){ ## spawn id, lines... -- a spawn record of the rig, by the session store's writer
	{ printf -- '---\nspawn-id: %s\n' "$1" ; shift ; printf '%s\n' "$@" ; printf -- '---\n\n# rig record\n' ; } | ( rigOwnerSpawnPut "$1" ) || rigRefuse "the spawn record $1 was not written"
}
rigRecordAt rig-orphan 'session-id: rig-orphan' 'owner: magic-coordinator' 'agent-less: true' 'children: rig-kid-a rig-kid-b' 'session-thread: CRIG00001:1700000000.000700' 'status: spawn-started'
rigRecordAt rig-kid-a 'session-id: rig-kid-a' 'owner: rig-member-a' 'status: spawn-succeeded'
rigRecordAt rig-kid-b 'session-id: rig-kid-b' 'owner: rig-member-b' 'status: spawn-started'
rigAssert "the agent-less coordinator-owned record is no coordinator thread" "$( rigFn AgentsToolsReviewFlowToolsSpawnParentThread rig-none rig-x ; echo " rc=$?" )" " rc=1"
rigFn AgentsToolsSpawnSessionParentClose "$rigWs/.local/agents/spawned/rig-orphan/rig-orphan.spawn.md" ; rigRc=$?
rigAssert "an orphaned parent is not closed while a child is open" "$rigRc $( sed -n 's/^status: //p' "$rigWs/.local/agents/spawned/rig-orphan/rig-orphan.spawn.md" )" "1 spawn-started"
rigRecordAt rig-kid-b 'session-id: rig-kid-b' 'owner: rig-member-b' 'status: spawn-failed'
rigFn AgentsToolsSpawnSessionParentClose "$rigWs/.local/agents/spawned/rig-orphan/rig-orphan.spawn.md" ; rigRc=$?
rigAssert "and is closed from its children's outcomes once they have closed, resolved-at stamped" "$rigRc $( sed -n 's/^status: //p' "$rigWs/.local/agents/spawned/rig-orphan/rig-orphan.spawn.md" ) $( grep -c '^resolved-at: ' "$rigWs/.local/agents/spawned/rig-orphan/rig-orphan.spawn.md" )" "0 spawn-failed 1"
rigRecordAt rig-gone-caller 'session-id: rig-gone-caller' 'owner: magic-coordinator' 'status: spawn-succeeded'
rigRecordAt rig-kid-c 'session-id: rig-kid-c' 'owner: rig-member-a' 'reports-to: rig-gone-caller:magic-coordinator' 'status: spawn-started'
rigAssert "a reports-to whose caller no longer runs falls back as the route's own steps do" "$( rigFn AgentsToolsRunRoute "$rigWs/.local/agents/spawned/rig-kid-c/rig-kid-c.spawn.md" )" "human-owner"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"

echo "-- --workers: at most that many children open at once, the rest queued on the record and started as children close --"
rm -f "$rigTmp/brief.rig-member-a" "$rigTmp/brief.rig-member-b"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --workers 1 rig-member-a rig-member-b )"
rigSessionId="$( printf '%s\n' "$rigOut" | awk -F= '$1 == "SESSION_ID" { print $2 ; }' )"
rigParentRecord="$rigWs/.local/agents/spawned/$rigSessionId/$rigSessionId.spawn.md"
rigAssert "one child is started, the other is queued on the record and named so" \
	"$( printf '%s\n' "$rigOut" | sed -n 's/^CHILDREN=//p' | awk '{ print NF ; }' ) $( printf '%s\n' "$rigOut" | sed -n 's/^PENDING=//p' ) $( sed -n 's/^workers: //p' "$rigParentRecord" )" "1 rig-member-b 1"
## The close's own post follows the status by a moment, so the record is read once both are there.
rigLeft=40 ; while { grep -q -x -F 'status: spawn-started' "$rigParentRecord" 2> /dev/null || ! sed -n 's/^posted: //p' "$rigParentRecord" | grep -q -E '(^| )end( |$)' ; } && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "the watcher starts the queued one once the first closes, then closes the parent over both, each post marked once" \
	"$( sed -n 's/^status: //p' "$rigParentRecord" ) $( grep -l -x -F "parent-session-id: $rigSessionId" "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | grep -c . ) $( grep -c -x 'pending: *' "$rigParentRecord" ) $( sed -n 's/^posted: //p' "$rigParentRecord" | LC_ALL=C tr ' ' '\n' | sed 's/:.*//' | LC_ALL=C sort | LC_ALL=C uniq -c | awk '{ printf "%s=%s ", $2, $1 ; }' )" \
	"spawn-succeeded 2 1 closed=2 end=1 start=1 started=1 "
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"
## The caller's own thread is the parent's, recorded before the first child starts.
rm -f "$rigTmp/brief.rig-member-a" "$rigTmp/brief.rig-member-b"
## The same call from a caller with a session thread of its own, which the agent-less parent takes.
rigOut="$( env -i MDAT_SPAWN_AGENT=magic-coordinator MDAT_SESSION_ID=rig-caller-session MDAT_SESSION_THREAD=CALLER01:1700000099.000099 \
	MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_TMP="$rigTmp" RIG_FN="$rigTool" \
	bash -c '
		case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
		cd "$MMDAPP" && exec bash "$RIG_FN" --spawn-session "$@"
	' rig-run-wrapper --routine-default rig-member-a rig-member-b <<< RIG-TASK-TEXT 2>&1 )"
rigSessionId="$( printf '%s\n' "$rigOut" | awk -F= '$1 == "SESSION_ID" { print $2 ; }' )"
rigAssert "the parent's record names the caller's thread, and the store's reader answers it" \
	"$( sed -n 's/^session-thread: //p' "$rigWs/.local/agents/spawned/$rigSessionId/$rigSessionId.spawn.md" ):$( rigThreadOf "$rigSessionId" )" \
	"CALLER01:1700000099.000099:CALLER01:1700000099.000099"
rigLeft=40 ; while grep -q -x -F 'status: spawn-started' "$rigWs/.local/agents/spawned/$rigSessionId/$rigSessionId.spawn.md" 2> /dev/null && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"

rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --workers 0 rig-member-a rig-member-b )" ; rigRc=$?
rigAssert "--workers 0 is refused, and nothing is started" "$rigRc $( printf '%s\n' "$rigOut" | grep -c -F 'requires a positive whole number' ) $( ls "$rigWs/.local/agents/spawned" 2> /dev/null | grep -c . )" "1 1 0"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --workers 2 rig-member-a )" ; rigRc=$?
rigAssert "--workers on a run that is not partitioned is refused" "$rigRc $( printf '%s\n' "$rigOut" | grep -c -F 'applies to a partitioned run only' ) $( ls "$rigWs/.local/agents/spawned" 2> /dev/null | grep -c . )" "1 1 0"

echo "-- --partition-scope: one child per member and scope, each named on its record and in its brief, a repeat once --"
rm -f "$rigTmp/brief.rig-member-a" "$rigTmp/brief.rig-member-b"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --partition-scope 'ns one' --partition-scope ns-two --partition-scope 'ns one' rig-member-a )"
rigSessionId="$( printf '%s\n' "$rigOut" | awk -F= '$1 == "SESSION_ID" { print $2 ; }' )"
rigParentRecord="$rigWs/.local/agents/spawned/$rigSessionId/$rigSessionId.spawn.md"
rigLeft=40 ; while grep -q -x -F 'status: spawn-started' "$rigParentRecord" 2> /dev/null && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "one member and two scopes, one repeated: two children under one agent-less parent, each record naming its scope" \
	"$( printf '%s\n' "$rigOut" | sed -n 's/^CHILDREN=//p' | awk '{ print NF ; }' ) $( sed -n 's/^scope: //p' $( grep -l -x -F "parent-session-id: $rigSessionId" "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null ) 2> /dev/null | LC_ALL=C sort | LC_ALL=C tr '\n' '|' )" \
	"2 ns one|ns-two|"
rigAssert "the brief of a scoped child names its scope, and the parent closes over both" \
	"$( grep -c -x -E 'scope: (ns one|ns-two)' "$rigTmp/brief.rig-member-a" 2> /dev/null ) $( sed -n 's/^status: //p' "$rigParentRecord" )" "1 spawn-succeeded"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --partition-scope "$( printf 'a\tb' )" rig-member-a )" ; rigRc=$?
rigAssert "a scope holding a tab or a line break is refused, and nothing is started" "$rigRc $( printf '%s\n' "$rigOut" | grep -c -F 'holds a line break or a tab' ) $( ls "$rigWs/.local/agents/spawned" 2> /dev/null | grep -c . )" "1 1 0"

echo "-- the route through an agent-less parent, its watcher's pass, and its watcher started again: read by the functions themselves --"
rigRecordAt rig-par 'session-id: rig-par' 'owner: magic-coordinator' 'agent-less: true' 'reports-to: rig-caller:magic-coordinator' 'parent-member: magic-coordinator' 'status: spawn-started'
rigRecordAt rig-kid-r 'session-id: rig-kid-r' 'owner: rig-member-a' 'reports-to: rig-par' 'parent-session-id: rig-par' 'status: spawn-started'
rigRecordAt rig-kid-q 'session-id: rig-kid-q' 'owner: rig-member-a' 'parent-session-id: rig-par' 'status: spawn-started'
rigAssert "a child that reports to the parent, and one that names only it as parent session, are routed where the parent reports" \
	"$( rigFn AgentsToolsRunRoute "$rigWs/.local/agents/spawned/rig-kid-r/rig-kid-r.spawn.md" ) $( rigFn AgentsToolsRunRoute "$rigWs/.local/agents/spawned/rig-kid-q/rig-kid-q.spawn.md" )" "rig-caller:magic-coordinator rig-caller:magic-coordinator"
rigRecordAt rig-loop 'session-id: rig-loop' 'owner: magic-coordinator' 'agent-less: true' 'reports-to: rig-loop' 'status: spawn-started'
rigRecordAt rig-kid-l 'session-id: rig-kid-l' 'owner: rig-member-a' 'reports-to: rig-loop' 'status: spawn-started'
rigAssert "one hop and no more: a parent that names itself ends in the route's own fallback" "$( rigFn AgentsToolsRunRoute "$rigWs/.local/agents/spawned/rig-kid-l/rig-kid-l.spawn.md" )" "human-owner"
rigRecordAt rig-held 'session-id: rig-held' 'owner: magic-coordinator' 'agent-less: true' 'reports-to: rig-gone:magic-coordinator' 'parent-member: magic-other' 'workers: 2' 'pending: rig-member-a rig-member-b' 'children:' 'status: spawn-started'
rigFn AgentsToolsSpawnSessionParentTick "$rigWs/.local/agents/spawned/rig-held/rig-held.spawn.md" ; rigRc=$?
rigAssert "the caller gone: the queue holds, no child is started, and that is said once" \
	"$rigRc $( sed -n 's/^pending: //p' "$rigWs/.local/agents/spawned/rig-held/rig-held.spawn.md" ) $( grep -l -x -F 'parent-session-id: rig-held' "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | grep -c . ) $( sed -n 's/^posted: //p' "$rigWs/.local/agents/spawned/rig-held/rig-held.spawn.md" )" \
	"1 rig-member-a rig-member-b 0 start caller-gone"
rigAssert "and the parent is not closed while its queue holds" "$( rigFn AgentsToolsSpawnSessionParentClose "$rigWs/.local/agents/spawned/rig-held/rig-held.spawn.md" ; echo "rc=$? $( sed -n 's/^status: //p' "$rigWs/.local/agents/spawned/rig-held/rig-held.spawn.md" )" )" "rc=1 spawn-started"
true & rigDeadPid=$! ; wait "$rigDeadPid" 2> /dev/null
rigRecordAt rig-dead 'session-id: rig-dead' 'owner: magic-coordinator' 'agent-less: true' 'reports-to: human-owner' 'children: rig-kid-x' 'status: spawn-started'
rigRecordAt rig-kid-x 'session-id: rig-kid-x' 'owner: rig-member-a' 'reports-to: rig-dead' 'parent-session-id: rig-dead' "host: $( hostname -s 2> /dev/null || echo unknown )" "run-process: $rigDeadPid Thu_Jan__1_00:00:00_2026" 'status: spawn-started'
touch -t 202601010000 "$rigWs/.local/agents/spawned/rig-kid-x/rig-kid-x.spawn.md"
rigFn AgentsToolsSpawnSessionParentTick "$rigWs/.local/agents/spawned/rig-dead/rig-dead.spawn.md" ; rigRc=$?
rigAssert "a dead child no control thread holds is closed by the death path, and the parent closes failed over it" \
	"$rigRc $( sed -n 's/^status: //p' "$rigWs/.local/agents/spawned/rig-kid-x/rig-kid-x.spawn.md" ) $( sed -n 's/^status: //p' "$rigWs/.local/agents/spawned/rig-dead/rig-dead.spawn.md" ) $( sed -n 's/^posted: //p' "$rigWs/.local/agents/spawned/rig-dead/rig-dead.spawn.md" )" \
	"0 spawn-ended-without-close spawn-failed start dead:rig-kid-x.spawn.md closed:rig-kid-x end"
rigRecordAt rig-wake 'session-id: rig-wake' 'owner: magic-coordinator' 'agent-less: true' 'reports-to: human-owner' 'children: rig-kid-a' "host: $( hostname -s 2> /dev/null || echo unknown )" "run-process: $rigDeadPid Thu_Jan__1_00:00:00_2026" 'status: spawn-started'
rigRecordAt rig-kid-a 'session-id: rig-kid-a' 'owner: rig-member-a' 'parent-session-id: rig-wake' 'status: spawn-succeeded'
rigFn AgentsToolsSpawnSessionParentRevive "$rigWs/.local/agents/spawned/rig-wake/rig-wake.spawn.md" ; rigRc=$?
rigLeft=20 ; while grep -q -x -F 'status: spawn-started' "$rigWs/.local/agents/spawned/rig-wake/rig-wake.spawn.md" 2> /dev/null && [ "$rigLeft" -gt 0 ] ; do sleep 1 ; rigLeft=$(( rigLeft - 1 )) ; done
rigAssert "a parent whose watcher is gone has it started again, named on its record, and it closes the parent" \
	"$rigRc $( LC_ALL=C grep -c -E "^run-process: [0-9]+ " "$rigWs/.local/agents/spawned/rig-wake/rig-wake.spawn.md" ) $( grep -c -F "run-process: $rigDeadPid " "$rigWs/.local/agents/spawned/rig-wake/rig-wake.spawn.md" ) $( sed -n 's/^status: //p' "$rigWs/.local/agents/spawned/rig-wake/rig-wake.spawn.md" )" \
	"0 1 0 spawn-succeeded"
rigAssert "a parent whose watcher runs, or that is closed, is not started again" "$( rigFn AgentsToolsSpawnSessionParentRevive "$rigWs/.local/agents/spawned/rig-wake/rig-wake.spawn.md" ; echo "rc=$?" )" "rc=1"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"

echo "-- a caller's own <type>-* and <type>-? --"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default 'rig-*' )"
rigAssert "rig-* names both members of the type, one session each" "$( printf '%s\n' "$rigOut" | grep -c -x -F 'MEMBERS=rig-member-a rig-member-b' ):$( printf '%s\n' "$rigOut" | grep -c '^CHILDREN=' )" "1:1"
rigWaitFor "$rigTmp/brief.rig-member-a" || rigRefuse "rig-member-a's own console never received a context: $( printf '%s\n' "$rigOut" | grep ERROR | sed -n 1p )"
rigWaitFor "$rigTmp/brief.rig-member-b" || rigRefuse "rig-member-b's own console never received a context"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default 'rig-?' )"
rigAssert "rig-? is a choice the caller makes: refused, nothing started, its candidates listed one a line" "$( printf '%s\n' "$rigOut" | grep -c -F 'rig-? is a choice: name the one member to start' ):$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' ):$( printf '%s\n' "$rigOut" | grep -c -x -e '  rig-member-a' -e '  rig-member-b' )" "1:0:2"
mkdir -p "$rigSkills/solo-one" && printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/solo-one/solo-one.basic.md"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default 'solo-?' )"
rigAssert "even with one member of the type: refused, its one candidate listed" "$( printf '%s\n' "$rigOut" | grep -c -F 'solo-? is a choice' ):$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' ):$( printf '%s\n' "$rigOut" | grep -c -x -e '  solo-one' )" "1:0:1"
rm -rf "$rigSkills/solo-one"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default 'nomember-*' )"
rigAssert "a type with no member is refused, naming the type" "$( printf '%s\n' "$rigOut" | grep -c -F 'names no member of the type nomember' ):$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" "1:0"

echo "-- no positional members: the routine's own single-member executors supplies the roster --"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine solo )"
rigAssert "lands"                                        "$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" 1
rigAssert "the executors member is the one spawned"      "$( printf '%s\n' "$rigOut" | grep -c -x -F 'MEMBERS=rig-member-a' )" 1
rigWaitFor "$rigTmp/brief.rig-member-a" || rigRefuse "rig-member-a's own console never received a context"
rm -f "$rigTmp/brief.rig-member-a"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"

echo "-- no positional members, executors a comma list with inner whitespace: trimmed per item, no fork --"
printf -- '---\nexecutors: rig-member-a,  rig-member-b\nmaintainers: rig-member-a\nrequires-session-kind: standalone\n---\n# rig multi-executor routine fixture with inner whitespace\n' \
	> "$rigSkills/rig-member-a/rig-member-a.multi.routine.md"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine multi )"
rigAssert "lands"                                        "$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" 1
rigAssert "both executors are the roster, trimmed"       "$( printf '%s\n' "$rigOut" | grep -c -x -F 'MEMBERS=rig-member-a rig-member-b' )" 1
rigWaitFor "$rigTmp/brief.rig-member-a" || rigRefuse "rig-member-a's own console never received a context"
rigWaitFor "$rigTmp/brief.rig-member-b" || rigRefuse "rig-member-b's own console never received a context"
rm -f "$rigTmp/brief.rig-member-a" "$rigTmp/brief.rig-member-b"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"

echo "-- a coworking routine with two members and no --participants: one session each, and the call says how to get one --"
printf -- '---\nexecutors: rig-member-a\nmaintainers: rig-member-a\nrequires-session-kind: coworking\n---\n# rig coworking routine fixture\n' > "$rigSkills/rig-member-a/rig-member-a.warnfix.routine.md"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine warnfix rig-member-a rig-member-b )"
rigAssert "two members partition, and the call says so and how to make one session" "$( printf '%s\n' "$rigOut" | grep -c '^CHILDREN=' ):$( printf '%s\n' "$rigOut" | grep -c -F 'WARNING: 2 members of a coworking routine and no --participants start 2 sessions' ):$( printf '%s\n' "$rigOut" | grep -c -F 'give --participants' )" "1:1:1"
rigWaitFor "$rigTmp/brief.rig-member-b" || rigRefuse "rig-member-b's own console never received a context: $( printf '%s\n' "$rigOut" | grep ERROR | sed -n 1p )"
rm -f "$rigTmp/brief.rig-member-a" "$rigTmp/brief.rig-member-b"
rm -rf "$rigSkills/rig-member-a/rig-member-a.warnfix.routine.md"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"

echo "-- executors is the \"any member\" shorthand: refused, nothing spawned --"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine wildcard )"
rigAssert "is refused"                                   "$( printf '%s\n' "$rigOut" | grep -c 'is not a plain comma-separated list of existing members' )" 1
rigAssert "nothing was spawned"                          "$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" 0

echo "-- executors is prose: refused the same way --"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine prose )"
rigAssert "is refused"                                   "$( printf '%s\n' "$rigOut" | grep -c 'is not a plain comma-separated list of existing members' )" 1
rigAssert "nothing was spawned"                          "$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" 0

echo "-- an explicit, unknown member: refused --"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default rig-member-no-such )"
rigAssert "is refused"                                   "$( printf '%s\n' "$rigOut" | grep -c 'no such team member' )" 1
rigAssert "nothing was spawned"                          "$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" 0

echo "-- a good first member and an unknown second one: nobody is started, nothing is left behind --"
## What a start leaves: a console run, a record, a board item, a post; counted after earlier starts have closed.
rigLeftBehind(){ printf '%s %s %s %s' "$( ls "$rigTmp" | grep -c '^brief\.' )" "$( ls "$rigWs/.local/agents/spawned" 2> /dev/null | grep -c . )" "$( find "$rigData/board" -type f 2> /dev/null | grep -c . )" "$( grep -c '^chat.postMessage ' "$rigTmp/calls" 2> /dev/null )" ; }
sleep 6
rigLeftBefore="$( rigLeftBehind )"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default rig-member-a rig-member-no-such )"
sleep 3
rigAssert "is refused, in one line that names the name that is wrong" "$( printf '%s\n' "$rigOut" | grep -c -x -F 'DistroAgentsDispatcher: spawn-session: ⛔ ERROR: no such team member: rig-member-no-such' ) $( printf '%s\n' "$rigOut" | grep 'ERROR' | grep -c -v -F 'SystemContext.SetInputSpec' )" "1 1"
rigAssert "no session is started"                         "$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" 0
rigAssert "the first member, a good one, is not started either: no console ran, and no record, no item and no thread is left" "$( rigLeftBehind )" "$rigLeftBefore"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default rig-member-a ../rig-member-b )"
sleep 3
rigAssert "nor with a second name that is no bare name: refused, nobody started, nothing left" "$( printf '%s\n' "$rigOut" | grep -c -F 'spawn-session: ❗ ASSERT: <team-member> must be a bare name' ) $( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' ) [$( rigLeftBehind )]" "1 0 [$rigLeftBefore]"

echo "-- both --routine and --routine-default: refused --"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --routine solo rig-member-a )"
rigAssert "is refused"                                   "$( printf '%s\n' "$rigOut" | grep -c 'use only one of --routine' )" 1

echo "-- neither --routine nor --routine-default: refused --"
rigOut="$( rigRun "RIG-TASK-TEXT" rig-member-a )"
rigAssert "is refused"                                   "$( printf '%s\n' "$rigOut" | grep -c 'exactly one of --routine' )" 1

echo "-- --routine with no value: refused with the one shared wording --"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine )"
rigAssert "is refused"                                   "$( printf '%s\n' "$rigOut" | grep -c 'routine requires <selector>' )" 1
rigAssert "nothing was spawned"                          "$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" 0

echo "-- --routine-default, the coworking kind routine held by two members --"
cp "$rigSkills/magic-team/magic-team.coworking.routine.md" "$rigSkills/rig-member-a/magic-team.coworking.routine.md"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default )"
rigAssert "is refused, as the resolver refuses a name held twice" "$( printf '%s\n' "$rigOut" | grep -c 'matches more than one routine file' )" 1
rigAssert "nothing was spawned"                          "$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" 0
rm -f "$rigSkills/rig-member-a/magic-team.coworking.routine.md"

echo "-- --description: passed unchanged to every spawn of the call, kept on each spawn's own record --"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"
rm -f "$rigTmp/brief.rig-member-a" "$rigTmp/brief.rig-member-b"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --description "rework the vars loader" rig-member-a rig-member-b )"
rigAssert "the session is started"                       "$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" 1
rigAssert "both spawn records keep the description as it was given" \
	"$( grep -h -c -x -F 'description: rework the vars loader' "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | awk '{ hitCount += $1 ; } END { print hitCount + 0 ; }' )" 2
rigWaitFor "$rigTmp/brief.rig-member-a" || rigRefuse "rig-member-a's own console never received a context"
rigWaitFor "$rigTmp/brief.rig-member-b" || rigRefuse "rig-member-b's own console never received a context"
chmod -R u+w -- "$rigWs/.local/agents/spawned" 2> /dev/null ; rm -rf "$rigWs/.local/agents/spawned"
rigOut="$( rigRun "RIG-TASK-TEXT" --routine-default --description )"
rigAssert "a description with no text is refused, and nothing is spawned" \
	"$( printf '%s\n' "$rigOut" | grep -c -- '--description requires <text>' ):$( printf '%s\n' "$rigOut" | grep -c '^SESSION_ID=' )" "1:0"
rigAssert "the syntax line of the operation names it"     "$( rigRun "" --no-such-option 2>&1 | grep -c -F -- '[--description <text>]' )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MAGIC SPAWN SESSION CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MAGIC_SPAWN_SESSION: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
