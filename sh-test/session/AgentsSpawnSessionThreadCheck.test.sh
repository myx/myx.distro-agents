#!/usr/bin/env bash
## Check of the session thread the spawn proxy opens and joins, and of what the spawn record says of its caller. See MAGIC.md.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
for rigHarness in "$rigHere"/*/AgentsUniversalHarness.sh ; do break ; done
## the address field name, read from the module that declares it; another module would answer nothing
rigReportsTo="$( sed -n 's/^agentsRunRouteField="\(.*\)"$/\1/p' "$rigHere"/*/AgentsTools.RunRoute.decl.include )"

## a rig that cannot reach its subject never reaches its PASS lines
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}

[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
[ -n "$rigReportsTo" ] || rigRefuse "the route field is not declared in AgentsTools.RunRoute.decl.include, so every row about it would compare an empty value"

## a spawn not waited for starts a detached control thread, which the rig ends before its tree is removed
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnSessionThreadCheck )" || exit 1
## ends every process whose working folder is in the rig's tree, read, noted and signalled at once
rigTreeEnd(){
	local treePids
	treePids="$( PATH="$rigProcPath" lsof -a -d cwd -Fpn 2> /dev/null | PATH="$rigProcPath" LC_ALL=C awk -v wantRoot="$rigTmp/" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/AgentsCwdPids.awk" )" || :
	[ -z "$treePids" ] || { rigProcNote $treePids ; rigProcSignalWithChildren KILL $treePids ; }
	return 0
}
## a filled sandbox input/ loses its write bits by contract
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigTreeEnd ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin"
## the rig has its own HOME and members: the caller's would post a failing scenario into the real team conversation
rigHome="$rigTmp/home"
rigMembers="$rigWs/.local/agents/members"
mkdir -p "$rigHome" "$rigMembers"
for rigMember in keeper-myx magic-coordinator magic-tester magic-team human-owner ; do
	mkdir -p "$rigMembers/$rigMember"
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigMembers/$rigMember/SKILL.md"
	[ "$rigMember" != human-owner ] || printf -- '---\nname: human-owner\nstatus: reference-only\n---\n' > "$rigMembers/$rigMember/SKILL.md"
	printf '# %s\n\nRig member.\n' "$rigMember" > "$rigMembers/$rigMember/$rigMember.basic.md"
	printf '# rig armed\n' > "$rigMembers/$rigMember/$rigMember.armed.md"
done
## a start resolves a routine in its own skillset, so the rig's routine is made there
printf -- '---\nexecutors: magic-coordinator\nmaintainers: magic-coordinator\nrequires-session-kind: coworking\n---\n# magic-team.coworking (rig)\n\nThe rig routine a start of this check may name.\n' \
	> "$rigMembers/magic-team/magic-team.coworking.routine.md"

cp "$rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: $rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"

## the stand-in console records the brief; the proxy greps it for --cli-configured and the marker name first
printf '%s\n' '#!/usr/bin/env bash' \
	'## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER and records the brief.' \
	'cat > "$RIG_SCENARIO/brief"' \
	'printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"' > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"

## one spawn, printing its output; the caller is a bare command line unless rigCaller gives it NAME=value words
rigCaller=()
rigSpawn(){ ## member (default keeper-myx), extra proxy arguments...
	local spawnMember="${1:-keeper-myx}"
	[ $# -eq 0 ] || shift
	: > "$rigTmp/calls"
	: > "$rigTmp/bodies"
	: > "$rigTmp/brief"
	( cd "$rigWs" && env -u MDAT_DATA_ROOT -u MDAT_DATA_ROOT_OF -u MDAT_SKILLSET_ROOT -u MDAT_TEAM_MEMBER -u MDAT_CALLER_WORKSPACE -u MDAT_SPAWN_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u MDAT_SESSION_ID -u MDAT_SESSION_THREAD -u MDAT_SESSION_WORKSPACE -u MDAT_SPAWN_AGENT \
		HOME="$rigHome" \
		"${rigCaller[@]+"${rigCaller[@]}"}" RIG_SCENARIO="$rigTmp" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" \
		bash "$rigTool" --intern-op-agent-spawn-proxy "$spawnMember" "$@" --dispatch-doc:none --wait --context rig-session-thread <<< "RIG-BRIEF-MARKER" 2>&1 ) || :
}
## posts of the last spawn: those that open a thread, and replies in one
rigOpeners(){ ## fixed text
	LC_ALL=C grep -F -- "$1" "$rigTmp/bodies" | grep -c -v -F '"thread_ts"' || :
}
rigReplies(){ ## fixed text
	LC_ALL=C grep -F -- "$1" "$rigTmp/bodies" | grep -c -F '"thread_ts"' || :
}
## the starter the session root of the last spawn names
rigStarter(){
	local starterText
	starterText="$( sed -n 's/.*started by \(.*\)","metadata".*/\1/p' "$rigTmp/bodies" | sed -n 1p | sed 's/\\n.*//' )"
	[ -n "$starterText" ] || starterText="$( LC_ALL=C awk 'index($0, "session start") && match($0, /by \*[^*]*\*/) { print substr($0, RSTART + 4, RLENGTH - 5) ; exit ; }' "$rigTmp/bodies" )"
	printf '%s' "$starterText"
}
## a member as the send shows it with no names row: its name once, with the default icon of its group
rigShown(){ ## member
	case "$1" in
		keeper-*) printf '🔏 *_%s_*' "$1" ;;
		*)        printf '🤖 *_%s_*' "$1" ;;
	esac
}
## the joined line of the last spawn, whole
rigJoined(){ ## member that joined, who the line is for as the header says it, what it was brought in for
	rigReplies "\"text\":\"$( rigShown "$1" ) → $2.\\n$1 joined: $3\""
}
## the spawn records of one coworking session, and one header of the newest record
rigRecordsOf(){ ## session id
	grep -l -x -F -- "session-id: $1" "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | awk 'END { print NR + 0 ; }'
}
rigNewest(){ ## header
	local newestFile
	newestFile="$( ls -t "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | sed -n 1p )"
	[ -n "$newestFile" ] || return 0
	LC_ALL=C sed -n "s/^$1: //p" "$newestFile" | sed -n 1p
}

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1"
		rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
		rigFails=$(( rigFails + 1 ))
	fi
}

## the post succeeds
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"
rigOut="$( rigSpawn )"
## the subject is reached before anything is asserted about it
grep -q 'RIG-BRIEF-MARKER' "$rigTmp/brief" || rigRefuse "the fake console never received the brief, so nothing below would be measured: $( printf '%s\n' "$rigOut" | grep 'ERROR' | sed -n 1p )"

rigAssert "the spawn launched" "$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=true$' )" 1
rigAssert "a bare command line: a run that starts its own session, and no parent session is recorded" "$( rigNewest start-context ):$( rigNewest parent-session-id )" "spawned:"
rigAssert "it reports to the person whose account started it at the console" "$( rigNewest "$rigReportsTo" )" "user-$( id -un )"
rigAssert "the opening is posted once, under the bot token" \
	"$( awk '$1 == "chat.postMessage" { print $2 ; }' "$rigTmp/calls" )" rig-bot-token-TEAM
rigAssert "the opening is the session's own post, seeded by the tooling: no author line, no addressee, and the default title of a raw spawn with a member" \
	"$( grep -c '→' "$rigTmp/bodies" ) $( rigOpeners '"text":"🧵 Session *keeper-myx, standalone ' ) $( grep -c -F '"sender":"magic-team","tracking":"session-root"' "$rigTmp/bodies" )" "0 1 1"
rigFirstSession="$( rigNewest session-id )"
## a session's name carries its short id, so two of one name are told apart
rigAssert "the record carries that default title: the member, standalone, its id, and the short id" \
	"$( rigNewest session-comment )" "keeper-myx, standalone $rigFirstSession (${rigFirstSession:0:8})"
rigAssert "the brief hands over session_thread_ts as <channel>:<ts>" \
	"$( grep '^session_thread_ts: ' "$rigTmp/brief" )" "session_thread_ts: DRIG00001:1.000001"

## the post fails: magic-team names no channel
printf 'SLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
## a resolved address is kept a day in dot files, so they go with the setting this scenario takes away
rm -f "$rigWs/.local/cache/comms/slack/".resolve-*.txt
rigOut="$( rigSpawn )"
rigAssert "a failed post still launches the spawn" "$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=true$' )" 1
rigAssert "a failed post posts nothing" "$( grep -c '^chat.postMessage ' "$rigTmp/calls" )" 0
rigAssert "a failed post is reported" "$( printf '%s\n' "$rigOut" | grep -c 'session thread not opened' )" 1
rigAssert "a failed post hands over no thread" \
	"$( grep -c '^session_thread_ts: none' "$rigTmp/brief" )" 1

echo "-- the session that spawns is the coworking session --"
## DRIG00001 answers as the owner's direct conversation: with no owner channel set the joined lines are refused
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSLACK_WORKSPACE_DOMAIN=rig.slack.com\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
## a native caller: a session of its own, never spawned by the proxy, acting as a member
rigCaller=( CLAUDE_CODE_SESSION_ID=rig-native-one MDAT_SPAWN_AGENT=magic-coordinator )
rigOut="$( rigSpawn keeper-myx --description "change the loader code" --session-name-or-comment "rework the vars loader" )"
rigAssert "the first member a native caller brings in: launched, in the caller's own session" \
	"$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=true$' ):$( rigRecordsOf rig-native-one )" "1:1"
rigAssert "it opens the session thread, naming who started the session and the session's name" \
	"$( rigStarter ):$( sed -n 's/.*"text":"🧵 Session \*\([^*]*\)\*.*/\1/p' "$rigTmp/bodies" | sed -n 1p )" "magic-coordinator:rework the vars loader ($( printf '%s' "$( rigNewest session-id )" | cut -c1-8 ))"
rigAssert "and says in it that it joined, with what it was brought in for" \
	"$( rigReplies 'keeper-myx joined: change the loader code' )" 1
rigAssert "its record names the member that made the spawn call, the calling session's own" "$( rigNewest parent-member )" magic-coordinator
rigAssert "a member brought into its caller's own session is inline, and that session is its parent" "$( rigNewest start-context ):$( rigNewest parent-session-id )" "inline:rig-native-one"
rigAssert "it reports to that session, which needs no address written" "$( rigNewest "$rigReportsTo" ):$( rigNewest parent-spawn-id )" ":rig-native-one"
rigAssert "the line is addressed to the member whose session brought it in, not to itself" \
	"$( rigJoined keeper-myx "$( rigShown magic-coordinator )" 'change the loader code' ):$( rigJoined keeper-myx "$( rigShown keeper-myx )" 'change the loader code' )" "1:0"
rigThreadOne="$( cat "$rigWs/.local/agents/sessions/rig-native-one/session.thread" 2> /dev/null )"
rigTrackOne="$( cat "$rigWs/.local/agents/sessions/rig-native-one/event-track.thread" 2> /dev/null )"
rigAssert "the session's thread and its tracking-thread are recorded under the caller's session id" \
	"$( [ -n "$rigThreadOne" ] && printf thread || printf none ):$( [ -n "$rigTrackOne" ] && printf track || printf none )" "thread:track"
rigAssert "the session's box in the tracking-thread links to the session thread's root in the team's conversation" \
	"$( grep -c -F "<https://rig.slack.com/archives/${rigThreadOne%%:*}/p$( printf '%s' "${rigThreadOne#*:}" | tr -d . )|🧵 thread>" "$rigTmp/bodies" )" 1
rigFirstSpawn="$( rigNewest spawn-id )"
rigOut="$( rigSpawn magic-tester --description "check it against the samples" --session-name-or-comment "a second name" )"
rigAssert "the second member the same caller brings in joins that session" \
	"$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=true$' ):$( rigRecordsOf rig-native-one )" "1:2"
rigAssert "it is inline too, with the same parent" "$( rigNewest start-context ):$( rigNewest parent-session-id )" "inline:rig-native-one"
rigSecondSpawn="$( rigNewest spawn-id )"
rigAssert "it opens no thread: its entry is a reply in the one the first opened, with its own description" \
	"$( rigOpeners '🧵 Session ' ):$( rigReplies 'magic-tester joined: check it against the samples' )" "0:1"
rigAssert "both hold the same session thread, and the same tracking-thread" \
	"$( cat "$rigWs/.local/agents/sessions/rig-native-one/session.thread" 2> /dev/null ):$( cat "$rigWs/.local/agents/sessions/rig-native-one/event-track.thread" 2> /dev/null ):$( rigNewest session-thread ):$( rigNewest agent-log-thread )" \
	"$rigThreadOne:$rigTrackOne:$rigThreadOne:$rigTrackOne"
rigAssert "each keeps a sandbox of its own, named by its own spawn id: a run's input and output are not shared" \
	"$( ls -d "$rigWs/.local/agents/spawned"/*/ 2> /dev/null | LC_ALL=C grep -c -e "/$rigFirstSpawn/\$" -e "/$( rigNewest spawn-id )/\$" ):$( [ -e "$rigWs/.local/agents/spawned/rig-native-one" ] && printf shared || printf none )" "2:none"
rigAssert "and its own run id, never the session's, as its spawn id" \
	"$( [ "$( rigNewest spawn-id )" != "rig-native-one" ] && [ "$( rigNewest spawn-id )" != "$rigFirstSpawn" ] && printf own || printf shared )" own
## another caller, another session
rigCaller=( CLAUDE_CODE_SESSION_ID=rig-native-two )
rigOut="$( rigSpawn keeper-myx --description "look at the logs" )"
rigAssert "a member another caller brings in gets that caller's session: the record names it" \
	"$( rigRecordsOf rig-native-two ):$( rigRecordsOf rig-native-one )" "1:2"
rigAssert "a run that only joins its caller's session gives it no title of its own: the caller's session has no record to carry one" \
	"$( rigNewest session-comment )" ""
rigAssert "a caller that acts as no member, and none said: its record names none" "$( rigNewest parent-spawn-id ):$( rigNewest parent-member )" "rig-native-two:"
## a post naming nobody in her direct conversation is headed as this conversation, never as @here
rigToNobody='this conversation'
rigAssert "a caller that acts as no member: the line is addressed to nobody, and still posted" \
	"$( rigJoined keeper-myx "$rigToNobody" 'look at the logs' ):$( rigJoined keeper-myx "$( rigShown keeper-myx )" 'look at the logs' )" "1:0"
## from inside a team session: the session it was handed
rigCaller=( MDAT_SPAWN_SESSION_ID=rig-run-inside MDAT_SESSION_ID=rig-team-session MDAT_SESSION_THREAD=CRIG00001:9.000009 MDAT_SPAWN_AGENT=keeper-myx )
rigOut="$( rigSpawn magic-tester --description "help with the samples" )"
rigAssert "a spawn made from inside a team session still joins that session, in its thread" \
	"$( rigRecordsOf rig-team-session ):$( rigNewest session-thread ):$( rigOpeners '🧵 Session ' ):$( rigReplies 'magic-tester joined: help with the samples' ):$( grep -c -F '"thread_ts":"9.000009"' "$rigTmp/bodies" )" "1:CRIG00001:9.000009:0:1:1"
rigAssert "it is joined, and its parent is the session it was spawned from, not the run that spawned it" "$( rigNewest start-context ):$( rigNewest parent-session-id ):$( rigNewest parent-spawn-id )" "joined:rig-team-session:rig-run-inside"
rigAssert "its line is addressed to the member of the session it was spawned from" \
	"$( rigJoined magic-tester "$( rigShown keeper-myx )" 'help with the samples' )" 1
rigOut="$( rigSpawn keeper-myx --description "a second run of its own" )"
rigAssert "a member that brings itself in: the line is addressed to nobody, never to itself" \
	"$( rigJoined keeper-myx "$rigToNobody" 'a second run of its own' ):$( rigJoined keeper-myx "$( rigShown keeper-myx )" 'a second run of its own' )" "1:0"
rigCaller=( MDAT_SPAWN_SESSION_ID=rig-run-inside MDAT_SESSION_ID=rig-team-session MDAT_SESSION_THREAD=CRIG00001:9.000009 MDAT_SPAWN_AGENT=rig-no-such-member )
rigOut="$( rigSpawn magic-tester --description "one more check" )"
rigAssert "a caller the send cannot address: the line is addressed to nobody, and still posted" \
	"$( rigJoined magic-tester "$rigToNobody" 'one more check' )" 1
## asked for plainly: a session of its own, from a caller that has one
rigCaller=( CLAUDE_CODE_SESSION_ID=rig-native-one MDAT_SPAWN_AGENT=magic-coordinator )
rigOut="$( rigSpawn keeper-myx --session-new --session-name-or-comment "a separate matter" )"
rigAssert "an explicit new session opens a thread of its own, the session's and no member's, under its own id" \
	"$( rigOpeners '"text":"🧵 Session *a separate matter ('$( printf '%s' "$( rigNewest session-id )" | cut -c1-8 )')*, started by magic-coordinator' ):$( [ "$( rigNewest session-id )" = "$( rigNewest spawn-id )" ] && printf own || printf joined ):$( rigRecordsOf rig-native-one )" "1:own:2"
rigAssert "a session of its own is spawned, and the caller's session is its parent" "$( rigNewest start-context ):$( rigNewest parent-session-id )" "spawned:rig-native-one"
rigSubSession="$( rigNewest session-id )"
## a subsession of that one, and one under that
rigCaller=( MDAT_SPAWN_SESSION_ID="$rigSubSession" MDAT_SESSION_ID="$rigSubSession" MDAT_SPAWN_AGENT=keeper-myx )
rigOut="$( rigSpawn magic-tester --session-new )"
rigAssert "a subsession names the session it was made from as its parent" "$( rigNewest start-context ):$( rigNewest parent-session-id )" "spawned:$rigSubSession"
rigSubSubSession="$( rigNewest session-id )"
rigCaller=( MDAT_SPAWN_SESSION_ID="$rigSubSubSession" MDAT_SESSION_ID="$rigSubSubSession" MDAT_SPAWN_AGENT=magic-tester )
rigOut="$( rigSpawn keeper-myx --session-new )"
rigAssert "a subsession of a subsession carries its own parent the same way" "$( rigNewest start-context ):$( rigNewest parent-session-id )" "spawned:$rigSubSubSession"
## a caller naming only its own run: its record names the session it joined
rigCaller=( MDAT_SPAWN_SESSION_ID="$rigSecondSpawn" MDAT_SPAWN_AGENT=magic-tester )
rigOut="$( rigSpawn keeper-myx --session-new )"
rigAssert "a caller that names only its own run: the session on its record is the parent, not its run id" "$( rigNewest start-context ):$( rigNewest parent-session-id ):$( rigNewest parent-spawn-id )" "spawned:rig-native-one:$rigSecondSpawn"
rigCaller=( CLAUDE_CODE_SESSION_ID=rig-native-one MDAT_SPAWN_AGENT=magic-coordinator )
rigOut="$( rigSpawn keeper-myx --session-new --session-id rig-native-one )"
rigAssert "a new session and a session to join, asked together, are refused and nothing is spawned" \
	"$( printf '%s\n' "$rigOut" | grep -c 'use only one of --session-id <session-id> | --session-new' ):$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=' )" "1:0"

echo "-- the spawn record says how the run was started, and which session started it --"
## sent into another session by its id, from inside a team session
rigCaller=( MDAT_SPAWN_SESSION_ID=rig-run-inside MDAT_SESSION_ID=rig-team-session MDAT_SESSION_THREAD=CRIG00001:9.000009 MDAT_SPAWN_AGENT=keeper-myx )
rigOut="$( rigSpawn magic-tester --session-id rig-native-one --description "sent into another session" )"
rigAssert "a member sent into another session by its id: joined, and the session that sent it is its parent" \
	"$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=true$' ):$( rigNewest session-id ):$( rigNewest start-context ):$( rigNewest parent-session-id )" "1:rig-native-one:joined:rig-team-session"
## a restart says both off the record it replaces, and they stand as said
rigCaller=()
rigOut="$( rigSpawn keeper-myx --session-id rig-native-one --start-context inline --parent-session rig-native-one )"
rigAssert "a restart's start context and parent session are recorded as its caller says them" \
	"$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=true$' ):$( rigNewest start-context ):$( rigNewest parent-session-id )" "1:inline:rig-native-one"
## a member with no session calls: the run reports to it
rigCaller=( MDAT_SPAWN_AGENT=magic-tester )
rigOut="$( rigSpawn keeper-myx )"
rigAssert "a calling member with no session: no parent session, and the run reports to that member" "$( rigNewest parent-session-id ):$( rigNewest "$rigReportsTo" )" ":magic-tester"
rigCaller=()
rigOut="$( rigSpawn keeper-myx --session-id rig-native-one --start-context inline --parent-session rig-native-one --reports-to rig-native-one:magic-coordinator )"
rigAssert "a restart's address is recorded as its caller says it" "$( rigNewest "$rigReportsTo" )" "rig-native-one:magic-coordinator"
## a restart of a run with no parent and no address has none, whoever restarts it
rigCaller=( MDAT_SPAWN_SESSION_ID=rig-run-inside MDAT_SESSION_ID=rig-team-session MDAT_SESSION_THREAD=CRIG00001:9.000009 MDAT_SPAWN_AGENT=keeper-myx )
rigOut="$( rigSpawn magic-tester --parent-none )"
rigAssert "a restart said to have no parent: no parent session and no address, though its caller has both" \
	"$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=true$' ):$( rigNewest parent-session-id ):$( rigNewest "$rigReportsTo" )" "1::"
rigOut="$( rigSpawn magic-tester --parent-none --parent-session rig-team-session )"
rigAssert "no parent and a parent, said together, are refused, and nothing is spawned" \
	"$( printf '%s\n' "$rigOut" | grep -c 'ERROR: use only one of --parent-session <session-id> | --parent-none' ):$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=' )" "1:0"
rigCaller=()
## a run reporting to no one is recorded so, and its brief says it ends when done
rigOut="$( rigSpawn keeper-myx --reports-to none )"
rigAssert "reports to no one: recorded, and its brief says it ends on its report, not on a dismissal" \
	"$( rigNewest "$rigReportsTo" ):$( grep -c 'You report to no one' "$rigTmp/brief" ):$( grep -c 'You never end on your own' "$rigTmp/brief" )" "none:1:0"
rigOut="$( rigSpawn keeper-myx --review-by 'rig:one:two' )"
rigAssert "a reviewer that is none of its forms is refused, and nothing is spawned" \
	"$( printf '%s\n' "$rigOut" | grep -c 'ERROR: --review-by requires a reviewer' ):$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=' )" "1:0"
rigOut="$( rigSpawn keeper-myx --reports-to 'rig:one:two' )"
rigAssert "an address that is none of its forms is refused, and nothing is spawned" \
	"$( printf '%s\n' "$rigOut" | grep -c 'ERROR: --reports-to requires' ):$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=' )" "1:0"
rigRecordsBefore="$( ls "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | awk 'END { print NR + 0 ; }' )"
rigOut="$( rigSpawn keeper-myx --start-context sideways )"
rigAssert "a start context that is none of the three is refused, and nothing is spawned" \
	"$( printf '%s\n' "$rigOut" | grep -c 'ERROR: --start-context requires spawned, inline or joined' ):$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=' )" "1:0"
rigOut="$( rigSpawn keeper-myx --parent-session '../rig-native-one' )"
rigAssert "a parent session that is no bare name is refused, and nothing is spawned" \
	"$( printf '%s\n' "$rigOut" | grep -c 'ASSERT: --parent-session must be a bare name' ):$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=' ):$(( $( ls "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | awk 'END { print NR + 0 ; }' ) - rigRecordsBefore ))" "1:0:0"

echo "-- the spawn record names the member that made the spawn call --"
## said by the proxy's caller, for a session whose environment names no member
rigCaller=( CLAUDE_CODE_SESSION_ID=rig-native-four )
rigOut="$( rigSpawn keeper-myx --calling-member magic-tester --description "said by its caller" )"
rigAssert "a native session that names no member, the calling member said: the record names it, and the joined line is addressed to it" \
	"$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=true$' ):$( rigNewest parent-spawn-id ):$( rigNewest parent-member ):$( rigJoined keeper-myx "$( rigShown magic-tester )" 'said by its caller' )" "1:rig-native-four:magic-tester:1"
rigCaller=( CLAUDE_CODE_SESSION_ID=rig-native-four MDAT_SPAWN_AGENT=magic-coordinator )
rigOut="$( rigSpawn keeper-myx --calling-member magic-tester --description "its own member stands" )"
rigAssert "a calling session whose environment names its member: that one stands, whatever is said" \
	"$( rigNewest parent-member ):$( rigJoined keeper-myx "$( rigShown magic-coordinator )" 'its own member stands' )" "magic-coordinator:1"
rigCaller=( CLAUDE_CODE_SESSION_ID=rig-native-four )
rigRecordsBefore="$( ls "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | awk 'END { print NR + 0 ; }' )"
rigOut="$( rigSpawn keeper-myx --calling-member '../magic-tester' )"
rigAssert "a calling member that is no bare name is refused, and nothing is spawned" \
	"$( printf '%s\n' "$rigOut" | grep -c 'ASSERT: --calling-member must be a bare name' ):$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=' ):$(( $( ls "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | awk 'END { print NR + 0 ; }' ) - rigRecordsBefore ))" "1:0:0"

echo "-- every starter that is no member names itself, and the root harness is read from its own record --"
## the schedule names itself and the start's origin
rigCaller=( MDAT_SPAWN_STARTED_BY="the schedule, work-duty.magic-coordinator" )
rigOut="$( rigSpawn keeper-myx --session-name-or-comment "a scheduled start" )"
rigAssert "a start the schedule made names the schedule and the duty's routine" \
	"$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=true$' ):$( rigStarter )" "1:the schedule, work-duty.magic-coordinator"
## a run's record names its routine and member, and both are the starter's
rigCaller=( MDAT_SPAWN_AGENT=magic-coordinator )
rigOut="$( rigSpawn keeper-myx --session-new --routine magic-team.coworking.routine.md )"
rigCaller=( MDAT_SPAWN_SESSION_ID="$( rigNewest spawn-id )" MDAT_SPAWN_AGENT=magic-coordinator )
rigOut="$( rigSpawn magic-tester --session-new --session-name-or-comment "a run of a spawned session" )"
rigAssert "a start a spawned run made names that run's member and its routine, off its record" \
	"$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=true$' ):$( rigStarter )" "1:magic-coordinator, magic-team.coworking"
## a root-harness session's starter is read off its own record, written here by the mint's own functions
rigRootHarnessSession=rig-root-harness
( export MMDAPP="$rigWs" ; recordDir=""
	. "$rigHere"/*/AgentsTools.SessionStore.Paths.decl.include || exit 1
	. "$rigHere"/*/AgentsTools.RootSession.decl.include || exit 1
	. "$rigHere"/*/AgentsTools.RootHarnessKind.decl.include || exit 1
	. "$rigHere"/*/AgentsTools.RoutineRootHarness.decl.include || exit 1
	recordDir="$( AgentsToolsSessionStorePathsToolsSessionChatDir "$rigRootHarnessSession" )" || exit 1
	mkdir -p "$recordDir" || exit 1
	AgentsToolsRootSessionRecord "$rigRootHarnessSession" "$$" || exit 1
	AgentsToolsRootHarnessKindWrite "$recordDir" none || exit 1
	AgentsToolsRoutineRootHarness "$recordDir" || exit 1
) || rigRefuse "the root harness's own record could not be written, so the root-harness rows would measure nothing"
rigCaller=( CLAUDE_CODE_SESSION_ID="$rigRootHarnessSession" )
rigOut="$( rigSpawn keeper-myx --session-name-or-comment "a root harness start" )"
rigAssert "a start the root harness made names it from its own record, never from a CheckList file name" \
	"$( printf '%s\n' "$rigOut" | grep -c '^LAUNCHED=true$' ):$( rigStarter )" "1:magic-coordinator, root-harness, user-$( id -un )"
## the record names the person at the console, the start line says it, and the run carries it on
rigAssert "the root harness's record names the person it serves" \
	"$( sed -n 's/^for-member: user-//p' "$rigWs/.local/agents/spawned/$rigRootHarnessSession/$rigRootHarnessSession.spawn.md" )" "$( id -un )"
rigAssert "and the start it makes says who it acted for, after its own routine" \
	"$( rigStarter )" "magic-coordinator, root-harness, user-$( id -un )"
rigAssert "and the run it made carries that person on, so a post of its own says it too" \
	"$( rigNewest for-member )" "user-$( id -un )"
## the control: a start serving nobody makes up no person
rigCaller=( MDAT_SPAWN_AGENT=magic-coordinator )
rigOut="$( rigSpawn keeper-myx )"
rigAssert "the control: a start that serves nobody records no person, and its root names the member that made the call" \
	"$( rigNewest for-member ):$( rigStarter )" ":magic-coordinator"
rigCaller=()

echo "-- a helper a native session brings in with the Agent tool hands back to the member that call was made as --"
## a native session with no record and no member: each call is served as a member, which the Agent tool says
rigBoardStates "$rigTmp/data" running
: > "$rigTmp/calls" ; : > "$rigTmp/bodies" ; : > "$rigTmp/brief"
## nobody waits, and the proxy asks again for a handback: the console keeps the first context alone
printf '%s\n' '#!/usr/bin/env bash' \
	'## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER and records the first context.' \
	'rigContext="$( cat )"' \
	'[ -s "$RIG_SCENARIO/brief" ] || printf "%s\n" "$rigContext" > "$RIG_SCENARIO/brief"' \
	'printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"' > "$rigWs/DistroAgentsConsole.sh"
rigServed(){ ## tool, arguments JSON, session words (NAME=value)...
	local servedTool="$1" servedArgs="$2" ; shift 2
	( cd "$rigWs" && printf '%s' "$servedArgs" | env -u MDAT_DATA_ROOT -u MDAT_DATA_ROOT_OF -u MDAT_SKILLSET_ROOT -u MDAT_TEAM_MEMBER -u MDAT_CALLER_WORKSPACE -u MDAT_SPAWN_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u MDAT_SESSION_ID -u MDAT_SESSION_THREAD -u MDAT_SESSION_WORKSPACE -u MDAT_SPAWN_AGENT \
		HOME="$rigHome" \
		"$@" RIG_SCENARIO="$rigTmp" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" \
		bash "$rigHarness" --intern-tool "$servedTool" --access-read-root "$rigTmp" 2>&1 ) || :
}
rigOut="$( rigServed Agent '{"agent":"keeper-myx","prompt":"RIG-AGENT-BRIEF","description":"hand it back"}' CLAUDE_CODE_SESSION_ID=rig-native-six )"
rigAgentPid="$( printf '%s\n' "$rigOut" | LC_ALL=C sed -n 's/^PID=\([0-9][0-9]*\)$/\1/p' | sed -n 1p )"
rigWaited=0
while ! grep -q 'RIG-AGENT-BRIEF' "$rigTmp/brief" 2> /dev/null && [ "$rigWaited" -lt 90 ] ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
grep -q 'RIG-AGENT-BRIEF' "$rigTmp/brief" || rigRefuse "the Agent tool's spawn never reached the console, so nothing below would be measured: $( printf '%s\n' "$rigOut" | grep ERROR | sed -n 1p )"
rigAgentRecord="$( grep -l -x -F 'parent-spawn-id: rig-native-six' "$rigWs/.local/agents/spawned"/*/*.spawn.md 2> /dev/null | sed -n 1p )"
[ -n "$rigAgentRecord" ] || rigRefuse "the spawn left no record that names the native session as its parent"
rigAgentField(){ ## header
	LC_ALL=C sed -n "s/^$1: //p" "$rigAgentRecord" | sed -n 1p
}
rigAssert "the parent session has no record of its own" "$( ls "$rigWs/.local/agents/spawned"/*/rig-native-six.spawn.md 2> /dev/null | awk 'END { print NR + 0 ; }' )" 0
rigAssert "the helper's record names the member the Agent call was made as" "$( rigAgentField owner ):$( rigAgentField parent-member )" "keeper-myx:magic-coordinator"
rigAssert "its joined line is addressed to that member" "$( rigJoined keeper-myx "$( rigShown magic-coordinator )" 'hand it back' )" 1
## the helper's own handback, with no addressee, into its session thread
rigOut="$( rigServed PostHandback '{"outcome":"RIG-HANDBACK-OUTCOME"}' MDAT_SPAWN_SESSION_ID="$( rigAgentField spawn-id )" MDAT_SPAWN_AGENT=keeper-myx MDAT_SESSION_ID=rig-native-six MDAT_SESSION_THREAD="$( rigAgentField session-thread )" )"
rigAssert "its handback is addressed to the member that spawned it" \
	"$( LC_ALL=C grep -F 'RIG-HANDBACK-OUTCOME' "$rigTmp/bodies" | grep -c -F "\"text\":\"$( rigShown keeper-myx ) → $( rigShown magic-coordinator ).\\n# 🏁 Handback" ):$( grep -c -F 'RIG-HANDBACK-OUTCOME' "$rigTmp/bodies" )" "1:1"
## the spawn runs on behind the Agent call: it is left to end before the rig's tree goes
rigWaited=0
while { [ "$( rigAgentField status )" = "spawn-started" ] || { [ -n "$rigAgentPid" ] && kill -0 "$rigAgentPid" 2> /dev/null ; } ; } && [ "$rigWaited" -lt 120 ] ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
## a process that outlived the status and pid ends here, not under rm
rigTreeEnd
rigCaller=()

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ SPAWN SESSION THREAD CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'SPAWN_SESSION_THREAD: OK (%d assertions, offline)\n' "$rigPasses"
