## The fixture machine and helpers of the member workspace checks (AgentsMemberWorkspace*Check.test.sh), sourced by each.
## Takes MMDAPP and MDLT_ORIGIN; leaves the fake curl first on PATH, the rig functions, and rigPasses and rigFails at 0.
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || rigRefuse "the tool is not at the origin this workspace resolves: $MDLT_ORIGIN"
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.MemberWorkspace.decl.include ] || rigRefuse "the member workspace include is not in the package under $MDLT_ORIGIN"
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/spawn-brief.document.format.md ] || rigRefuse "the brief template is not in the package under $MDLT_ORIGIN"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package: sh-test/check-fixtures/rig-processes.include.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMemberWorkspaceCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
## A loop in the code under test must end the check rather than hang it: nothing here legitimately runs long.
rigProcNote $$
( sleep 3300 ; rigProcSignal TERM $$ ) > /dev/null 2>&1 &
rigDog=$! ; rigProcNote "$rigDog"
## The watchdog itself is stopped before its sleep: a sleep ended first would let it signal a check that finished.
trap 'rigProcSignalWithChildren TERM "$rigDog" || : ; wait "$rigDog" 2> /dev/null || : ; chmod -R u+rwX -- "$rigTmp" 2> /dev/null || : ; rigControlThreadsEnd "$rigTmp" || : ; rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/bin"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/member-workspace-check.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: sh-test/check-fixtures/member-workspace-check.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"

rigFails=0 rigPasses=0
rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills"
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}

## ---- the fixture machine: ws-here is current, ws-there and ws-third hold others, ws-rig has no index row, ws-gone no folder.
rigMemberFiles(){ ## directory, member, where -- a member directory with the files a help, a send or a spawn reads; its skill file says where it is
	mkdir -p "$1"
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$1/$2.basic.md"
	printf '# rig armed\n' > "$1/$2.armed.md"
	printf -- '---\nname: %s\n---\n\n# %s, set up in %s\n' "$2" "$2" "$3" > "$1/SKILL.md"
}
rigMemberHome(){ ## workspace, member -- that member's own directory in that workspace's source
	printf '%s\n' "$rigTmp/work/$1/source/myx/pkg/skillset/$2"
}
rigView(){ ## workspace -- its member set view, which holds its own members only
	printf '%s\n' "$rigTmp/work/$1/.local/agents/members"
}
rigTeamRoutine(){ ## the team's own directory -- the one coworking routine in it, which a session names by default
	printf -- '---\nexecutors: magic-coordinator\nmaintainers: magic-coordinator\ninvitees: magic-team\nrequires-session-kind: coworking\n---\n# rig coworking routine fixture\n' > "$1/magic-team.coworking.routine.md"
}
rigMemberAt(){ ## workspace, member -- sets the member up there: its directory, linked into the view
	rigMemberFiles "$( rigMemberHome "$1" "$2" )" "$2" "$1"
	[ "$2" != magic-team ] || rigTeamRoutine "$( rigMemberHome "$1" "$2" )"
	mkdir -p "$( rigView "$1" )"
	ln -sfn "$( rigMemberHome "$1" "$2" )" "$( rigView "$1" )/$2"
}
rigIdx(){ ## member, workspace, link kind -- one row of the members index, and the member set up there when that workspace is on the machine
	## The row carries the workspace root; ws-gone's is where the list says it was.
	local idxWs="$2"
	[ "$2" != ws-gone ] || idxWs="gone/ws-gone"
	mkdir -p "$rigTmp/home/.agents/magic-team"
	printf '%s\t%s\t%s\tmyx/pkg/skillset/%s\t%s\n' "$1" "$rigTmp/work/$idxWs" "$3" "$1" "$( rigMemberHome "$idxWs" "$1" )" >> "$rigTmp/home/.agents/magic-team/members.registry"
	[ ! -d "$rigTmp/work/$idxWs" ] || rigMemberAt "$idxWs" "$1"
}
rigScopeOf(){ ## workspace, member, lines... -- that member's scope file in that workspace
	local scopeWs="$1" scopeMember="$2" ; shift 2
	mkdir -p "$rigTmp/work/$scopeWs/.local/.agents"
	printf '%s\n' "$@" > "$rigTmp/work/$scopeWs/.local/.agents/$scopeMember.agent.env"
}
rigConsole(){ ## workspace, label -- a console that records where it was started, the member set root it was given and what it was given
	sed "s/__LABEL__/$2/g" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/member-workspace-check.console.stub.sh" > "$rigTmp/work/$1/DistroAgentsConsole.sh" || rigRefuse "could not install the stand-in console of $1"
	chmod +x "$rigTmp/work/$1/DistroAgentsConsole.sh"
}
rigWorld(){ ## -- a fresh machine: workspaces, members, scopes, registries, the members index and the tracked list
	## A spawn leaves some of its files read-only: made writable first, so the fresh machine starts from nothing.
	chmod -R u+rwX -- "$rigTmp/work" "$rigTmp/home" 2> /dev/null || : ; rm -rf "$rigTmp/work" "$rigTmp/home"
	mkdir -p "$rigTmp/home/elsewhere/members" "$rigTmp/work/decoy"
	local wsName memberName
	for wsName in ws-here ws-there ws-third ws-rig ; do mkdir -p "$rigTmp/work/$wsName/.local/.agents" "$rigTmp/work/$wsName/.local/agents/members" ; done
	## a member set root set somewhere else, as a caller may carry one: every member it holds in one folder
	for memberName in keeper-here keeper-there keeper-nowhere client-nrt magic-team human-owner magic-coordinator ; do rigMemberFiles "$rigTmp/home/elsewhere/members/$memberName" "$memberName" elsewhere ; done
	mkdir -p "$rigTmp/home/.agents/magic-team" ; : > "$rigTmp/home/.agents/magic-team/members.registry"
	rigIdx keeper-here ws-here source-symlink
	rigIdx keeper-both ws-here origin-symlink ; rigIdx keeper-both ws-there source-symlink
	rigIdx client-nrt ws-there source-symlink
	rigIdx keeper-multi ws-there origin-symlink ; rigIdx keeper-multi ws-third source-symlink
	rigIdx keeper-nosrc ws-there origin-symlink ; rigIdx keeper-nosrc ws-third .local-symlink
	rigIdx keeper-nowhere ws-nolist source-symlink
	rigIdx keeper-gone ws-gone source-symlink
	rigIdx keeper-gonemix ws-gone source-symlink ; rigIdx keeper-gonemix ws-there origin-symlink
	rigIdx keeper-pre ws-the source-symlink
	rigIdx keeper-rel ws-rel source-symlink
	rigIdx keeper-there ws-there source-symlink
	rigIdx human-owner ws-here source-symlink ; rigIdx human-owner ws-there origin-symlink
	rigIdx magic-team ws-here source-symlink ; rigIdx magic-team ws-there origin-symlink
	rigIdx magic-coordinator ws-here source-symlink
	## set up here and on no index
	rigMemberAt ws-here keeper-unknown
	rigMemberAt ws-third magic-team
	for memberName in client-nrt keeper-there magic-team ; do rigMemberAt ws-rig "$memberName" ; done
	rigTeamRoutine "$rigTmp/home/elsewhere/members/magic-team"
	## the tracked workspaces: a trailing slash, a longer decoy name, a relative line, a comment, a blank line, a missing directory
	printf '%s\n' "$rigTmp/work/ws-here" "$rigTmp/work/ws-there/" "$rigTmp/work/decoy/ws-there-old" "# a comment" "" "ws-rel" "$rigTmp/work/ws-third" "$rigTmp/work/gone/ws-gone" > "$rigTmp/home/.agents/magic-team/known-workspaces.registry"
	rigScopeOf ws-here magic-team 'SLACK_CHANNEL_MAGIC_TEAM=CHERE0001' 'SLACK_CHANNEL_HUMAN_OWNER=UHEREOWNER' 'SLACK_BOT_TOKEN=rig-bot-token-HERE' 'SLACK_WORKSPACE_DOMAIN=here.slack.invalid'
	rigScopeOf ws-here keeper-here 'WHERE=ws-here' 'SLACK_USER_TOKEN=rig-user-token-KHERE'
	rigScopeOf ws-here keeper-both 'WHERE=ws-here' 'SLACK_USER_TOKEN=rig-user-token-KBOTHHERE'
	rigScopeOf ws-here magic-coordinator 'WHERE=ws-here' 'SLACK_USER_TOKEN=rig-user-token-COORDHERE'
	rigScopeOf ws-there magic-team 'SLACK_CHANNEL_MAGIC_TEAM=CTHERE0001' 'SLACK_CHANNEL_HUMAN_OWNER=UTHEREOWNER' 'SLACK_BOT_TOKEN=rig-bot-token-THERE' 'SLACK_WORKSPACE_DOMAIN=there.slack.invalid'
	rigScopeOf ws-there client-nrt 'WHERE=ws-there' 'CLIENT_SLACK_USER_TOKEN=rig-user-token-NRTTHERE' 'CLIENT_JIRA_SITE=jira-there.invalid' 'CLIENT_JIRA_USER=nrt@rig.invalid' 'CLIENT_JIRA_API_TOKEN=rig-jira-token-THERE'
	rigScopeOf ws-there keeper-both 'WHERE=ws-there' 'SLACK_USER_TOKEN=rig-user-token-KBOTHTHERE'
	rigScopeOf ws-there keeper-multi 'WHERE=ws-there'
	rigScopeOf ws-there keeper-nosrc 'WHERE=ws-there'
	rigScopeOf ws-there keeper-there 'WHERE=ws-there' 'SLACK_USER_TOKEN=rig-user-token-KTHERE'
	rigScopeOf ws-there magic-coordinator 'WHERE=ws-there' 'SLACK_USER_TOKEN=rig-user-token-COORDTHERE'
	rigScopeOf ws-third keeper-multi 'WHERE=ws-third'
	rigScopeOf ws-third keeper-nosrc 'WHERE=ws-third'
	rigScopeOf ws-third magic-team 'SLACK_CHANNEL_MAGIC_TEAM=CTHIRD0001' 'SLACK_BOT_TOKEN=rig-bot-token-THIRD'
	rigScopeOf ws-rig magic-team 'SLACK_CHANNEL_MAGIC_TEAM=CRIG000001' 'SLACK_BOT_TOKEN=rig-bot-token-RIG'
	rigScopeOf ws-rig client-nrt 'WHERE=ws-rig' 'CLIENT_SLACK_USER_TOKEN=rig-user-token-NRTRIG' 'CLIENT_JIRA_SITE=jira-rig.invalid' 'CLIENT_JIRA_USER=rig@rig.invalid' 'CLIENT_JIRA_API_TOKEN=rig-jira-token-RIG'
	printf '%s\n' 'keeper-here 🔧 Hera Keeper herakeep' 'keeper-both 🔧 Both Keeper bothkeep' > "$rigTmp/work/ws-here/.local/agents/team-members-names.registry"
	printf '%s\n' 'client-nrt 🐭 Magic Vane dispatchr' 'keeper-both 🔧 Both Keeper bothkeep' 'keeper-there 🔧 There Keeper therekeep' > "$rigTmp/work/ws-there/.local/agents/team-members-names.registry"
	printf '%s\n' 'client-nrt 🐭 Rig Persona rigalias' > "$rigTmp/work/ws-rig/.local/agents/team-members-names.registry"
	## A start resolves its CLI service before it writes anything: each workspace names a tier and its preset.
	for wsName in ws-here ws-there ws-third ws-rig ; do
		printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigTmp/work/$wsName/.local/.agents/magic-team.agent.env"
		printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigTmp/work/$wsName/.local/.agents/preset-rig-cli.agent.env"
	done
	rigConsole ws-here HERE ; rigConsole ws-there THERE ; rigConsole ws-third THIRD ; rigConsole ws-rig RIG
	## client-nrt's contacts in each workspace holding it, so a client send passes the outbound contact gate.
	type rigContactSeed > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-contacts.include.sh" || exit 1
	for wsName in ws-there ws-rig ; do
		rigContactSeed "$rigTmp/work/$wsName/.local/agents/team-data-root" client-nrt rig-team-there CTHERE0001 -
		rigContactSeed "$rigTmp/work/$wsName/.local/agents/team-data-root" client-nrt rig-owner-there UTHEREOWNER -
		rigContactSeed "$rigTmp/work/$wsName/.local/agents/team-data-root" client-nrt rig-team-rig CRIG000001 -
	done
	: > "$rigTmp/calls" ; : > "$rigTmp/envs" ; : > "$rigTmp/bodies"
}
rigIndexOff(){ ## -- the members index and the tracked list set aside, as on a machine that has none
	mv "$rigTmp/home/.agents/magic-team/members.registry" "$rigTmp/home/.agents/magic-team/members.registry.off" ; mv "$rigTmp/home/.agents/magic-team/known-workspaces.registry" "$rigTmp/home/.agents/magic-team/known-workspaces.registry.off"
}
rigIndexOn(){ ## -- and back
	mv "$rigTmp/home/.agents/magic-team/members.registry.off" "$rigTmp/home/.agents/magic-team/members.registry" ; mv "$rigTmp/home/.agents/magic-team/known-workspaces.registry.off" "$rigTmp/home/.agents/magic-team/known-workspaces.registry"
}
rigListAdd(){ ## path -- one more tracked workspace
	printf '%s\n' "$1" >> "$rigTmp/home/.agents/magic-team/known-workspaces.registry"
}

## ---- running: no member set root is given to a call; rigPre adds to its environment
rigPre=()
rigRunIn(){ ## workspace, args... -- one dispatcher call from that workspace; stdout in out, stderr in err, returns its status
	: > "$rigTmp/calls" ; : > "$rigTmp/envs" ; : > "$rigTmp/bodies"
	( cd "$rigTmp/work/$1" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/$1" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" ${rigPre[@]+"${rigPre[@]}"} \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "${@:2}" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
}
rigTraceIn(){ ## workspace, args... -- the same under bash -x; the trace in $rigTmp/trace
	: > "$rigTmp/calls" ; : > "$rigTmp/envs" ; : > "$rigTmp/bodies"
	( cd "$rigTmp/work/$1" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/$1" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" ${rigPre[@]+"${rigPre[@]}"} \
		bash -x "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "${@:2}" ) > "$rigTmp/out" 2> "$rigTmp/trace" < /dev/null
}
rigResolve(){ ## workspace, member, operation -- the resolver on its own; stdout in resOut, stderr in resErr, returns its status
	( env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/$1" MDLT_ORIGIN="$MDLT_ORIGIN" MDSC_CMD=RigCmd bash -c '. "$1" ; AgentsToolsMemberWorkspaceResolve "$2" "$3"' rig-resolve "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.MemberWorkspace.Resolve.decl.include "$2" "${3:-RigOp}" ) > "$rigTmp/resOut" 2> "$rigTmp/resErr"
}
rigBring(){ ## workspace, member, operation -- the bring on its own, under the member set root rigPre carries, if any; stdout in brOut, stderr in brErr, returns its status
	( env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/$1" MDLT_ORIGIN="$MDLT_ORIGIN" MDSC_CMD=RigCmd ${rigPre[@]+"${rigPre[@]}"} bash -c '. "$1" ; AgentsToolsMemberWorkspaceSkillsetBring "$2" "$3"' rig-bring "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.MemberWorkspace.Resolve.decl.include "$2" "${3:-RigOp}" ) > "$rigTmp/brOut" 2> "$rigTmp/brErr"
}
rigHolding(){ ## file, fixed text -- how many lines hold it
	grep -c -F -- "$2" "$1" 2> /dev/null || :
}
rigLines(){ ## file -- how many lines it has
	awk 'END { print NR + 0 ; }' "$1" 2> /dev/null
}
rigText(){ ## -- the text field of the first posted body, escapes as sent
	sed -n '1s/^{"channel":"[^"]*","text":"//; 1s/","blocks":.*//; 1s/"}$//; 1p' "$rigTmp/bodies"
}
rigChannel(){ ## -- the channel of the first posted body
	sed -n '1s/^{"channel":"\([^"]*\)".*/\1/p' "$rigTmp/bodies"
}
rigTokens(){ ## -- the token of every chat.postMessage, space separated
	awk '$1 == "chat.postMessage" { printf "%s ", $2 ; }' "$rigTmp/calls"
}
rigEnvOf(){ ## method, field -- that field of the first logged call of that method
	LC_ALL=C awk -v methodName="$1" -v fieldName="$2" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceEnvField.awk" "$rigTmp/envs"
}
rigEnvLine(){ ## method -- the whole environment line of the first logged call of that method
	awk -v methodName="$1" '$1 == methodName { print ; exit ; }' "$rigTmp/envs"
}
rigHelpNames(){ ## armed file -- how many lines of the last call's stderr name that file as the one a help read
	rigHolding "$rigTmp/err" "($1)"
}
rigQuiet(){ ## -- how many lines of the last call's stderr say anything about a workspace being changed or a member brought
	LC_ALL=C grep -c -i -E 'switch|tracked|moved to|brought' "$rigTmp/err" || :
}
rigTreeSum(){ ## workspace -- a checksum of the file list and contents under that workspace's own .local, so a write there shows
	( cd "$rigTmp/work/$1/.local" 2> /dev/null && LC_ALL=C find . -type f -exec cksum {} + 2> /dev/null ) | LC_ALL=C sort | cksum
}

## keeper-there holds settings of several systems in ws-there only; a system is the keys with its prefix.
rigFallbackSaid(){ ## -- how many lines of the last call's stderr say a member's own settings are read from elsewhere
	rigHolding "$rigTmp/err" "holds no settings of its own in"
}
## The channel and bot are the calling workspace's; the member's own identity and name row come from its workspace.
rigBotOnce(){ ## method, args... -- one Slack operation from ws-here; how many calls of that method it made, and by which token
	rigRunIn ws-here "${@:2}"
	awk -v methodName="$1" '$1 == methodName { callCount++ ; callTokens = callTokens " " $2 ; } END { print callCount + 0 callTokens ; }' "$rigTmp/calls"
}
rigSpawnIn(){ ## workspace, member, extra args... -- the spawn proxy asked for that member from that workspace, task text on stdin; output in out
	: > "$rigTmp/calls" ; : > "$rigTmp/envs" ; : > "$rigTmp/bodies" ; rm -f "$rigTmp"/launched.* "$rigTmp"/roots.* "$rigTmp"/brief.*
	( cd "$rigTmp/work/$1" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/$1" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" ${rigPre[@]+"${rigPre[@]}"} \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy "$2" "${@:3}" --dispatch-doc:none --wait --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT"
}
rigLaunched(){ ## -- where each console was started: HERE THERE THIRD RIG, nothing for none
	local launchLabel launchOut=""
	for launchLabel in HERE THERE THIRD RIG ; do
		if [ -f "$rigTmp/launched.$launchLabel" ] ; then launchOut="$launchOut $launchLabel=$(< "$rigTmp/launched.$launchLabel" )" ; fi
	done
	## The pattern stands in a variable: bash 3.2 splits a quoted pattern at its own slashes.
	local launchStem="$rigTmp/work/"
	launchOut=${launchOut//"$launchStem"/}
	printf '%s\n' "${launchOut# }"
}
## A console is started with MDAT_SKILLSET_ROOT unset (AgentsToolsSpawnConsoleLaunch, -u): the member folder belongs to the tooling, and the session resolves it at its entry (AgentsToolsMemberWorkspaceRoot).
rigRoots(){ ## label -- the member set root that console was given at each start, as member=root under the rig tree, sorted, space separated
	[ -f "$rigTmp/roots.$1" ] || return 0
	LC_ALL=C sort "$rigTmp/roots.$1" | LC_ALL=C awk -v workStem="$rigTmp/work/" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceRootsRead.awk"
}
rigSettle(){ ## label... -- wait, bounded, for those consoles to have been started, then let detached work finish
	local settleLabel settleLeft=20
	for settleLabel in "$@" ; do
		while [ ! -f "$rigTmp/launched.$settleLabel" ] && [ "$settleLeft" -gt 0 ] ; do sleep 1 ; settleLeft=$(( settleLeft - 1 )) ; done
	done
	sleep 3
	## A post into a tracking thread is queued and drained apart, paced, by a job of its own that outlives the call.
	settleLeft=600
	while compgen -G "$rigTmp/work/*/.local/agents/event-track-send/*/[0-9]*" > /dev/null && [ "$settleLeft" -gt 0 ] ; do sleep 0.2 ; settleLeft=$(( settleLeft - 1 )) ; done
}
rigSettleCount(){ ## label, count -- wait, bounded, for that console to have been started that many times
	local countLeft=20 countSeen
	while countSeen="$( LC_ALL=C grep -c . "$rigTmp/roots.$1" 2> /dev/null )" ; [ "${countSeen:-0}" -lt "$2" ] && [ "$countLeft" -gt 0 ] ; do sleep 1 ; countLeft=$(( countLeft - 1 )) ; done
}
rigBoardItems(){ ## workspace -- how many dispatch items that workspace's board holds
	find "$rigTmp/work/$1/.local/agents/team-data-root/board" -name 'dispatch-*.md' 2> /dev/null | awk 'END { print NR + 0 ; }'
}
rigSpawnedCount(){ ## workspace -- how many spawn records of a member that workspace holds, an agent-less parent's not counted
	( cd "$rigTmp/work/$1/.local/agents/spawned" 2> /dev/null && LC_ALL=C grep -L -x -F 'agent-less: true' */*.md 2> /dev/null | awk 'END { print NR + 0 ; }' ) || printf 0
}
rigRetrySpawn(){ ## close mode -- one async spawn of keeper-there, invited into ws-here, then a bounded wait for its own close to stamp the record, and another for the rest of that close
	rm -f "$rigTmp"/start.* "$rigTmp/record.path" "$rigTmp/transcript.seen" ; : > "$rigTmp/calls" ; : > "$rigTmp/bodies"
	local retryRc=0 retryLeft=30 retryShell
	( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_CLOSE="$1" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy keeper-there --spawn-cli-service rig-service --dispatch-doc:none --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT" || retryRc=$?
	while [ "$retryLeft" -gt 0 ] && ! { [ -s "$rigTmp/record.path" ] && grep -q '^resolved-at: ' "$(< "$rigTmp/record.path" )" 2> /dev/null ; } ; do sleep 1 ; retryLeft=$(( retryLeft - 1 )) ; done
	## The end is said after the record closes, so the closing shell (PID= of the receipt) is waited out.
	retryShell="$( sed -n '/^PID=/ { s///p ; q ; }' "$rigTmp/out" )"
	retryLeft=30
	while [ "$retryLeft" -gt 0 ] && [ -n "$retryShell" ] && kill -0 "$retryShell" 2> /dev/null ; do sleep 1 ; retryLeft=$(( retryLeft - 1 )) ; done
	return "$retryRc"
}
rigStarts(){ ## -- each start seen, with the record status at that start: launch=<status> true=<status>
	printf 'launch=%s true=%s' "$( cat "$rigTmp/start.launch" 2> /dev/null || printf none )" "$( cat "$rigTmp/start.true" 2> /dev/null || printf none )"
}
rigSpawnDocIn(){ ## workspace, member, source and dispatch document args... -- rigSpawnIn with a dispatch document of the caller's choosing
	: > "$rigTmp/calls" ; : > "$rigTmp/envs" ; : > "$rigTmp/bodies" ; rm -f "$rigTmp"/launched.* "$rigTmp"/roots.* "$rigTmp"/brief.*
	( cd "$rigTmp/work/$1" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/$1" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy "$2" "${@:3}" --wait --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT"
}
rigThree(){ ## record or board item -- its executing, paying and member's workspace, and how many lines hold each: e/p/m n/n/n
	awk -F': ' -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceThree.awk" "$1" 2> /dev/null
}
rigRecordOf(){ ## workspace, member -- the newest spawn record of that member kept in that workspace
	local recordFiles
	recordFiles="$( LC_ALL=C grep -l -x "owner: $2" "$rigTmp/work/$1"/.local/agents/spawned/*/*.spawn.md 2> /dev/null || : )"
	## Split on newlines alone: a workspace path may hold a space.
	[ -z "$recordFiles" ] || { local IFS=$'\n' ; ls -t $recordFiles | sed -n 1p ; }
}
rigStartContext(){ ## -- the small grey text of the run box of the start post among the posted bodies, its host and its date masked
	sed -n '/"tracking":"start"/ { s/.*"text":"\(🖥 [^"]*\)".*/\1/ ; /^🖥 / { s/<!date[^>]*>/<date>/g ; s/^🖥 [^ ]* /🖥 <host> / ; p ; } ; }' "$rigTmp/bodies"
}
## Spawn settings are the CLI service, tier and credentials; the console records what its reads answer.
rigPayWorld(){ ## -- a fresh machine whose workspaces each hold spawn settings of their own, and ws-here the recording console
	rigWorld
	local payWs
	for payWs in here there third ; do
		LC_ALL=C grep -v '^SPAWN_TIER_NORMAL=' "$rigTmp/work/ws-$payWs/.local/.agents/magic-team.agent.env" > "$rigTmp/pay.off" || : ; cat "$rigTmp/pay.off" > "$rigTmp/work/ws-$payWs/.local/.agents/magic-team.agent.env"
		printf 'SPAWN_TIER_NORMAL=rig-cli-%s\nWEB_ALLOW_PREFIXES=https://%s.invalid/\n' "$payWs" "$payWs" >> "$rigTmp/work/ws-$payWs/.local/.agents/magic-team.agent.env"
		printf 'PRESET_CLI_SERVICE=grok\nPRESET_MODEL_OR_MACRO=tier-%s\nXAI_API_KEY=rig-xai-%s\n' "$payWs" "$payWs" > "$rigTmp/work/ws-$payWs/.local/.agents/preset-rig-cli-$payWs.agent.env"
	done
	printf 'SLACK_CHANNEL_EVENT_TRACK=CTRACK0001\n' >> "$rigTmp/work/ws-here/.local/.agents/magic-team.agent.env"
	cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/member-workspace-check.console-paying.stub.sh" "$rigTmp/work/ws-here/DistroAgentsConsole.sh" || rigRefuse "could not install the paying console"
	chmod +x "$rigTmp/work/ws-here/DistroAgentsConsole.sh"
	rm -f "$rigTmp"/paid.*
}
rigPaid(){ ## [start] -- what the console's own reads answered at that start (launch, or true for the handback retry), the workspace each came from: cli/tier/credential/not-a-spawn-setting
	LC_ALL=C sed -e 's/SPAWN_CLI_SERVICE=grok\(-native\)\{0,1\} HARNESS_MODEL_MAIN=tier-\([a-z]*\)/\2\1\/\2/' -e 's/SPAWN_CLI_SERVICE= HARNESS_MODEL_MAIN= XAI_API_KEY= /-\/-\/- /' -e 's/ XAI_API_KEY=rig-xai-/\//' -e 's/ WEB_ALLOW_PREFIXES=https:\/\//\//' -e 's/\.invalid\/$//' "$rigTmp/paid.HERE.${1:-launch}" 2> /dev/null
}
rigPayTeam(){ ## workspace, name -- that name set to pay for every spawn of that workspace
	printf 'SPAWN_SETTINGS_WORKSPACE=%s\n' "$2" >> "$rigTmp/work/$1/.local/.agents/magic-team.agent.env"
}
rigPayTeamOff(){ ## workspace -- and taken out again
	LC_ALL=C grep -v '^SPAWN_SETTINGS_WORKSPACE=' "$rigTmp/work/$1/.local/.agents/magic-team.agent.env" > "$rigTmp/pay.off" || : ; cat "$rigTmp/pay.off" > "$rigTmp/work/$1/.local/.agents/magic-team.agent.env"
}
rigPayRefused(){ ## -- how the last spawn was refused: its rc, what was launched, the records it added since rigSpawnedBefore
	printf '%s [%s] %s' "$rigRc" "$( rigLaunched )" "$(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore ))"
}
rigSessionIn(){ ## workspace, args... -- --spawn-session from that workspace
	: > "$rigTmp/calls" ; : > "$rigTmp/envs" ; : > "$rigTmp/bodies" ; rm -f "$rigTmp"/launched.* "$rigTmp"/roots.* "$rigTmp"/brief.*
	( cd "$rigTmp/work/$1" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/$1" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --spawn-session "${@:2}" ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT"
}
rigNoteOwner(){ ## -- whose workspace the note read last is: the RIG-<w>-SESSION it holds
	LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceNoteOwner.awk" "$rigTmp/out" "$rigTmp/err"
}
rigRootIn(){ ## workspace, args... -- --intern-root-harness from that workspace
	: > "$rigTmp/calls" ; : > "$rigTmp/envs" ; : > "$rigTmp/bodies" ; rm -f "$rigTmp"/launched.* "$rigTmp"/roots.* "$rigTmp"/brief.*
	( cd "$rigTmp/work/$1" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/$1" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-root-harness "${@:2}" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
}
rigLoopIn(){ ## workspace -- --intern-main-loop --one from that workspace
	: > "$rigTmp/calls" ; : > "$rigTmp/envs" ; : > "$rigTmp/bodies" ; rm -f "$rigTmp"/launched.* "$rigTmp"/roots.* "$rigTmp"/brief.*
	( cd "$rigTmp/work/$1" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/$1" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-main-loop --one ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
}
rigToolIn(){ ## workspace the session runs in, the member set root the session was given, agent, tool, json -- one harness tool call as that agent; output in out
	: > "$rigTmp/calls" ; : > "$rigTmp/envs" ; : > "$rigTmp/bodies" ; rm -f "$rigTmp"/launched.* "$rigTmp"/roots.* "$rigTmp"/brief.*
	## A spawned session has a thread of its own, in the team's channel of the workspace it runs in.
	local toolChannel=CHERE0001 ; [ "$1" != ws-there ] || toolChannel=CTHERE0001
	## Each call is read on its own: the send operation refuses a body the session sent a moment ago, so what it kept is dropped.
	rm -f "$rigTmp/work"/*/.local/agents/sessions/*/sent.recent
	( cd "$rigTmp/work/$1" && printf '%s' "$5" | env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/$1" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$2" RIG_SCENARIO="$rigTmp" \
		MDAT_DATA_ROOT="$rigTmp/work/$1/.local/agents/team-data-root" MDAT_SESSION_THREAD="$toolChannel:1700000000.000100" MDAT_SPAWN_SESSION_ID="rig-session-$3" MDAT_SPAWN_AGENT="$3" MDAT_HARNESS_WAIT_TIMEOUT=1 bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsUniversalHarness.sh --intern-tool "$4" ) > "$rigTmp/out" 2> "$rigTmp/err"
}
## ws-third's service is a native client, so a brief built for it reads differently.
rigArgs(){ ## [start] -- what the console was started with at that start (launch, or true for the handback retry)
	cat "$rigTmp/args.HERE.${1:-launch}" 2> /dev/null
}
rigAsked(){ ## record -- the workspace that paid for it and the service it was started on by name: paying/asked, - for none
	awk -F': ' -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceAsked.awk" "$1" 2> /dev/null
}
rigBriefReader(){ ## file -- which harness a brief in it was built for, by its skillset-reader line: own, native, both or none
	case "$( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceBriefReader.awk" "$1" 2> /dev/null || printf '0:0' )" in (1:0) printf own ;; (0:1) printf native ;; (0:0) printf none ;; (*) printf both ;; esac
}
rigPayClear(){ ## -- what the console left of its last starts
	rm -f "$rigTmp"/paid.* "$rigTmp"/args.* "$rigTmp"/launched.* "$rigTmp"/roots.* "$rigTmp"/brief.*
}
rigReturnItem(){ ## item stem -- that task on ws-here's board, running
	printf -- '---\ntype: task\n---\n\nRIG-RETURN-ITEM-TEXT\n' | rigOwnerWs="$rigTmp/work/ws-here" rigOwnerData="$rigTmp/work/ws-here/.local/agents/team-data-root" rigOwnerBoardPut running "$1.md"
}
rigReturn(){ ## item stem -- the coordinator returns that item for corrections; the restart it makes is waited for
	local returnRc=0
	rigPayClear
	rigRunIn ws-here --return-review --team-member magic-coordinator "$1" --message "RIG-CORRECTIONS" || returnRc=$?
	rigSettle HERE
	return "$returnRc"
}
rigSwitchRoot(){ ## skillset root carried -- the root after a switch from ws-here to ws-there
	env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$1" bash -c '. "$1" ; AgentsToolsMemberWorkspace "$2" ; printf "%s" "${MDAT_SKILLSET_ROOT:-}"' rig-switch "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.MemberWorkspace.decl.include "$rigTmp/work/ws-there"
}
