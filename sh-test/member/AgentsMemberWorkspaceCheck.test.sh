#!/usr/bin/env bash
## Behavioural check: an operation naming a team member runs in the workspace it was called from, and an invited
## member brings only its skillset and its own system settings. Offline: stub curl and console over a fixture machine.
## The rule in full, and what the stubs cannot show: MAGIC.md, "AgentsMemberWorkspaceCheck".
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"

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

rigWorld
rigRunIn ws-here --agents-config-option keeper-here --select WHERE ; rigRc=$?
[ "$rigRc" = 0 ] && [ "$(< "$rigTmp/out" )" = "ws-here" ] || rigRefuse "the baseline config select did not answer from the current workspace, so no row below would be measured: rc=$rigRc $( LC_ALL=C grep -m1 -E 'ERROR|WARNING' "$rigTmp/err" )"
rigResolve ws-here client-nrt RigOp ; resRc=$?
[ "$resRc" = 0 ] && [ -n "$(< "$rigTmp/resOut" )" ] || rigRefuse "the resolver is not callable on its own or does not resolve the baseline member: rc=$resRc $(< "$rigTmp/resErr" )"
rigBring ws-here keeper-there RigOp ; brRc=$?
[ "$brRc" = 0 ] && [ -n "$(< "$rigTmp/brOut" )" ] || rigRefuse "the bring is not callable on its own or does not bring the baseline member: rc=$brRc $(< "$rigTmp/brErr" )"
[ -d "$( rigView ws-there )/keeper-there" ] && [ ! -e "$( rigView ws-here )/keeper-there" ] || rigRefuse "the fixture does not hold the invited member in its own workspace's view only, so no row below would tell the two views apart"

echo "-- 1. the resolver: the current workspace first, then a source link, then the first tracked --"
rigResolve ws-here keeper-here ; resRc=$?
rigAssert "a member in the current workspace: nothing printed, no refusal"   "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigResolve ws-here keeper-both ; resRc=$?
rigAssert "present here and a source link elsewhere: the current workspace still wins" "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigResolve ws-here client-nrt ; resRc=$?
rigAssert "a member only elsewhere, a source link: that workspace's absolute path" "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [$rigTmp/work/ws-there] []"
rigResolve ws-here keeper-multi ; resRc=$?
rigAssert "in two other workspaces, the source link listed second wins over the first listed" "$resRc [$(< "$rigTmp/resOut" )]" "0 [$rigTmp/work/ws-third]"
rigResolve ws-here keeper-nosrc ; resRc=$?
rigAssert "in two other workspaces and no source link: the first tracked one"  "$resRc [$(< "$rigTmp/resOut" )]" "0 [$rigTmp/work/ws-there]"
rigResolve ws-third keeper-both ; resRc=$?
rigAssert "from another workspace the same member resolves to its source link, not to where the caller is" "$resRc [$(< "$rigTmp/resOut" )]" "0 [$rigTmp/work/ws-there]"
rigResolve ws-there keeper-here ; resRc=$?
rigAssert "and the other way: a member present only in ws-here resolves there from ws-there" "$resRc [$(< "$rigTmp/resOut" )]" "0 [$rigTmp/work/ws-here]"
rigResolve ws-there keeper-both ; resRc=$?
rigAssert "a member present in the current workspace of a second pair: no switch" "$resRc [$(< "$rigTmp/resOut" )]" "0 []"
rigAssert "a name is mapped to the tracked line whose last segment equals it, trailing slash dropped, a longer decoy name unused" "$( rigResolve ws-here client-nrt ; cat "$rigTmp/resOut" )" "$rigTmp/work/ws-there"
rigResolve ws-here keeper-pre ; resRc=$?
rigAssert "a workspace name that is only a prefix of a tracked one matches nothing: a named refusal" "$resRc [$(< "$rigTmp/resOut" )] $( rigHolding "$rigTmp/resErr" "member 'keeper-pre' is in the team members index but is present in no tracked workspace" )" "1 [] 1"
rigResolve ws-here keeper-rel ; resRc=$?
rigAssert "a relative tracked line is not a workspace path: a named refusal"   "$resRc [$(< "$rigTmp/resOut" )]" "1 []"
rigListAdd "$rigTmp/work/ws-rel" ; mkdir -p "$rigTmp/work/ws-rel"
rigResolve ws-here keeper-rel ; resRc=$?
rigAssert "accepted sibling: with an absolute line for it the same member resolves to it" "$resRc [$(< "$rigTmp/resOut" )]" "0 [$rigTmp/work/ws-rel]"
rigResolve ws-here keeper-unknown ; resRc=$?
rigAssert "a name the index does not know: not refused, nothing printed"    "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigResolve ws-third magic-team ; resRc=$?
rigAssert "magic-team is never resolved, though the index holds rows for it and none where it is asked for" "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigResolve ws-third human-owner ; resRc=$?
rigAssert "human-owner is never resolved either"                           "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigResolve ws-here '' ; resRc=$?
rigAssert "an empty name is not resolved"                                  "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigResolve ws-rig client-nrt ; resRc=$?
rigAssert "a current workspace the index has no row for never switches, whatever the member"  "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigResolve ws-rig keeper-nowhere ; resRc=$?
rigAssert "and not even a known member of no tracked workspace is refused there" "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigIndexOff
rigResolve ws-here client-nrt ; resRc=$?
rigAssert "no members index at all: nothing printed, no refusal"           "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigIndexOn
rigResolve ws-here client-nrt RigOpName ; resRc=$?
rigAssert "control: with the index back the same call resolves"            "$resRc [$(< "$rigTmp/resOut" )]" "0 [$rigTmp/work/ws-there]"
rigWorld

echo "-- 2. the resolver's failure rules, each with an accepted sibling, and what each message names --"
rigResolve ws-here keeper-nowhere --some-op ; resRc=$?
rigAssert "(a) a known member present in no tracked workspace: rc 1, nothing on stdout" "$resRc [$(< "$rigTmp/resOut" )]" "1 []"
rigAssert "(a) the error names the command, the operation and the member, says nothing was done, then where it was asked for from, where its workspace was looked for and the workspaces the index gives it" "$(< "$rigTmp/resErr" )" "⛔ ERROR: RigCmd --some-op: member 'keeper-nowhere' is in the team members index but is present in no tracked workspace -- nothing was done. It was asked for from $rigTmp/work/ws-here, where it is not set up, and its own workspace was looked for among the tracked workspaces of this machine ($rigTmp/home/.agents/magic-team), which hold none of: $rigTmp/work/ws-nolist"
mkdir -p "$rigTmp/work/ws-nolist" ; rigListAdd "$rigTmp/work/ws-nolist"
rigResolve ws-here keeper-nowhere ; resRc=$?
rigAssert "(a) accepted sibling: tracked and present on the machine, the same member resolves" "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [$rigTmp/work/ws-nolist] []"
rigResolve ws-here keeper-gone ; resRc=$?
rigAssert "(b) a chosen path missing on the machine: rc 1, nothing on stdout"  "$resRc [$(< "$rigTmp/resOut" )]" "1 []"
rigAssert "(b) the error names the member and the path, says nothing was done, then where it was asked for from and what the index says is in the missing workspace" "$(< "$rigTmp/resErr" )" "⛔ ERROR: RigCmd RigOp: the workspace of member 'keeper-gone' is not present on this machine: $rigTmp/work/gone/ws-gone -- nothing was done. It was asked for from $rigTmp/work/ws-here, where it is not set up, and the machine's members index says its skillset and its own access are in that workspace, which is missing."
rigResolve ws-here keeper-gonemix ; resRc=$?
rigAssert "(b) the source link is chosen and is missing, so it is a refusal rather than a quiet fall back to the other workspace" "$resRc [$(< "$rigTmp/resOut" )] $( rigHolding "$rigTmp/resErr" "not present on this machine: $rigTmp/work/gone/ws-gone" )" "1 [] 1"
mkdir -p "$rigTmp/work/gone/ws-gone"
rigResolve ws-here keeper-gone ; resRc=$?
rigAssert "(b) accepted sibling: with the directory there the same member resolves" "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [$rigTmp/work/gone/ws-gone] []"
rigResolve ws-here keeper-gonemix ; resRc=$?
rigAssert "(b) and the mixed member too, to its source link"                "$resRc [$(< "$rigTmp/resOut" )]" "0 [$rigTmp/work/gone/ws-gone]"
rigResolve ws-here keeper-unknown ; resRc=$?
rigAssert "(c) a name not in the index is not refused by the resolver, with the same lists that refuse the others" "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigWorld ; rm -f "$rigTmp/home/.agents/magic-team/known-workspaces.registry"
rigResolve ws-here client-nrt ; resRc=$?
rigAssert "(a) no tracked list at all: a member elsewhere is in no tracked workspace"  "$resRc [$(< "$rigTmp/resOut" )] $( rigHolding "$rigTmp/resErr" "present in no tracked workspace" )" "1 [] 1"
rigResolve ws-here keeper-here ; resRc=$?
rigAssert "(a) accepted sibling: a member present in the current workspace needs no list"  "$resRc [$(< "$rigTmp/resOut" )] [$(< "$rigTmp/resErr" )]" "0 [] []"
rigWorld

echo "-- 3. the member's part: an invited member's skillset is brought from the workspace it is set up in, and nothing else --"
rigWorld
rigBring ws-here keeper-here ; brRc=$?
rigAssert "a member set up here brings nothing: nothing printed, no refusal" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [] []"
rigBring ws-here keeper-both ; brRc=$?
rigAssert "set up here and elsewhere too: nothing either, this workspace's own is read" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [] []"
rigBring ws-here keeper-there ; brRc=$?
rigAssert "an invited member, set up only elsewhere: that workspace's member set view, a tab, that workspace" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [$( rigView ws-there )"$'\t'"$rigTmp/work/ws-there] []"
rigPre=( "MDAT_SKILLSET_ROOT=$( rigView ws-here )" )
rigBring ws-here keeper-there ; brRc=$?
rigAssert "the same where the caller's root is this workspace's own view, by name" "$brRc [$(< "$rigTmp/brOut" )]" "0 [$( rigView ws-there )"$'\t'"$rigTmp/work/ws-there]"
rigPre=( "MDAT_SKILLSET_ROOT=$( rigView ws-there )" )
rigBring ws-here keeper-there ; brRc=$?
rigAssert "a caller that already reads the member's root is given that same root back, so nothing is left to change" "$brRc [$( LC_ALL=C cut -f1 "$rigTmp/brOut" )]" "0 [$( rigView ws-there )]"
rigPre=( "MDAT_SKILLSET_ROOT=$rigTmp/home/elsewhere/members" )
rigBring ws-here keeper-there ; brRc=$?
rigAssert "a root a caller carries is never read for an invited member: the folder is the one the member registries give, resolved per call" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [$( rigView ws-there )"$'\t'"$rigTmp/work/ws-there] []"
rigBring ws-here keeper-multi ; brRc=$?
rigAssert "and that root names neither the folder looked in nor the member: the member is brought from its source link's workspace" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [$( rigView ws-third )"$'\t'"$rigTmp/work/ws-third] []"
rigPre=()
rigBring ws-here keeper-multi ; brRc=$?
rigAssert "set up in two others: the view of the workspace the resolver names, its source link" "$brRc [$(< "$rigTmp/brOut" )]" "0 [$( rigView ws-third )"$'\t'"$rigTmp/work/ws-third]"
rigBring ws-there keeper-here ; brRc=$?
rigAssert "and the other way: in ws-there a member set up only in ws-here brings ws-here's view" "$brRc [$(< "$rigTmp/brOut" )]" "0 [$( rigView ws-here )"$'\t'"$rigTmp/work/ws-here]"
rigBring ws-here keeper-unknown ; brRc=$?
rigAssert "a name the index does not know brings nothing and is not refused" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [] []"
rigBring ws-here magic-team ; brRc=$?
rigAssert "magic-team brings nothing"                                      "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [] []"
rigBring ws-rig keeper-here ; brRc=$?
rigAssert "in a workspace the index has no row for, nobody is invited: nothing brought, whoever the member" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [] []"
rm -f "$( rigView ws-there )/keeper-there"
rigBring ws-here keeper-there --some-op ; brRc=$?
rigAssert "(c) the member's directory is not in its own workspace's view: rc 1, nothing on stdout" "$brRc [$(< "$rigTmp/brOut" )]" "1 []"
rigAssert "(c) the error names the command, the operation, the member, the workspace we run from, what is missing, and where it was looked for and why there" "$(< "$rigTmp/brErr" )" "⛔ ERROR: RigCmd --some-op: member 'keeper-there' cannot be brought into the workspace this operation runs from, $rigTmp/work/ws-here: its skillset cannot be read -- nothing was done. Looked for its member directory at $( rigView ws-there )/keeper-there, in $rigTmp/work/ws-there, the workspace the machine's members index ($rigTmp/home/.agents/magic-team/members.registry) says it is set up in."
rigMemberAt ws-there keeper-there
rigBring ws-here keeper-there ; brRc=$?
rigAssert "(c) accepted sibling: set up there again, the same member is brought" "$brRc [$( LC_ALL=C cut -f1 "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [$( rigView ws-there )] []"
rm -f "$( rigView ws-there )/magic-team"
rigBring ws-here keeper-there --some-op ; brRc=$?
rigAssert "(d) the view of the member's workspace holds the member but not the team's own folder: rc 1, nothing on stdout" "$brRc [$(< "$rigTmp/brOut" )]" "1 []"
rigAssert "(d) the error names the command, the operation, the member, the workspace we run from, what is missing, and where it was looked for and why there" "$(< "$rigTmp/brErr" )" "⛔ ERROR: RigCmd --some-op: member 'keeper-there' cannot be brought into the workspace this operation runs from, $rigTmp/work/ws-here: the team's own folder cannot be read where its skillset is -- nothing was done. Looked for the team's directory at $( rigView ws-there )/magic-team, in $rigTmp/work/ws-there, the workspace the machine's members index ($rigTmp/home/.agents/magic-team/members.registry) says the member is set up in."
rigBring ws-there keeper-there ; brRc=$?
rigAssert "(d) called from that same workspace the member is set up here and nothing is brought, so the bring does not stop it" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [] []"
rigMemberAt ws-there magic-team
rigBring ws-here keeper-there ; brRc=$?
rigAssert "(d) accepted sibling: with the team's folder in that view again, the same member is brought" "$brRc [$( LC_ALL=C cut -f1 "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [$( rigView ws-there )] []"
rigBring ws-here keeper-nowhere --some-op ; brRc=$?
rigAssert "(a) a known member in no tracked workspace is stopped by the resolver's own message, once" "$brRc [$(< "$rigTmp/brOut" )] $( rigHolding "$rigTmp/brErr" "⛔ ERROR: RigCmd --some-op: member 'keeper-nowhere' is in the team members index but is present in no tracked workspace -- nothing was done." ) $( rigLines "$rigTmp/brErr" )" "1 [] 1 1"
mkdir -p "$rigTmp/work/ws-nolist" ; rigListAdd "$rigTmp/work/ws-nolist"
rigBring ws-here keeper-nowhere ; brRc=$?
rigAssert "(a) tracked and on the machine, but the member is not set up there: stopped as (c), naming that workspace's view" "$brRc [$(< "$rigTmp/brOut" )] $( rigHolding "$rigTmp/brErr" "Looked for its member directory at $( rigView ws-nolist )/keeper-nowhere, in $rigTmp/work/ws-nolist, the workspace" )" "1 [] 1"
rigMemberAt ws-nolist magic-team ; rigMemberAt ws-nolist keeper-nowhere
rigBring ws-here keeper-nowhere ; brRc=$?
rigAssert "(a) accepted sibling: tracked, on the machine and set up there, the same member is brought" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [$( rigView ws-nolist )"$'\t'"$rigTmp/work/ws-nolist] []"
rigBring ws-here keeper-gone ; brRc=$?
rigAssert "(b) a workspace missing on the machine is stopped by the resolver's own message, once" "$brRc [$(< "$rigTmp/brOut" )] $( rigHolding "$rigTmp/brErr" "⛔ ERROR: RigCmd RigOp: the workspace of member 'keeper-gone' is not present on this machine: $rigTmp/work/gone/ws-gone -- nothing was done." ) $( rigLines "$rigTmp/brErr" )" "1 [] 1 1"
rigMemberAt gone/ws-gone magic-team ; rigMemberAt gone/ws-gone keeper-gone
rigBring ws-here keeper-gone ; brRc=$?
rigAssert "(b) accepted sibling: with the workspace there and the member set up in it, the same member is brought" "$brRc [$(< "$rigTmp/brOut" )] [$(< "$rigTmp/brErr" )]" "0 [$( rigView gone/ws-gone )"$'\t'"$rigTmp/work/gone/ws-gone] []"

echo "-- 4. the dispatcher: an operation naming a member set up here is unchanged --"
rigWorld
rigRunIn ws-here --agents-config-option keeper-here --select WHERE ; rigRc=$?
rigAssert "a member in the current workspace: its own scope, no note about a workspace on stderr" "$rigRc $(< "$rigTmp/out" ) $( rigQuiet )" "0 ws-here 0"
rigRunIn ws-here --agents-config-option keeper-both --select WHERE ; rigRc=$?
rigAssert "present in both: the current workspace's scope"                 "$rigRc $(< "$rigTmp/out" )" "0 ws-here"
rigRunIn ws-rig --agents-config-option client-nrt --select WHERE ; rigRc=$?
rigAssert "from a rig workspace the index has no row for: its own scope, whoever the member" "$rigRc $(< "$rigTmp/out" )" "0 ws-rig"
rigRunIn ws-here --member-help --team-member keeper-here ; rigRc=$?
rigAssert "its skillset is read from this workspace's own view: the help names its armed file there" "$rigRc $( rigHelpNames "$( rigView ws-here )/keeper-here/keeper-here.armed.md" )" "0 1"
rigRunIn ws-here --agents-config-option keeper-unknown --select WHERE ; rigRc=$?
rigUnknownWith="$rigRc $(< "$rigTmp/out" ) $(< "$rigTmp/err" )"
rigIndexOff
rigRunIn ws-here --agents-config-option keeper-unknown --select WHERE ; rigRc=$?
rigUnknownWithout="$rigRc $(< "$rigTmp/out" ) $(< "$rigTmp/err" )"
rigIndexOn
rigAssert "a name not in the index: the operation answers exactly as with no index at all" "$rigUnknownWith" "$rigUnknownWithout"
rigRunIn ws-here --agents-config-option keeper-here --select WHERE ; rigRc=$?
rigWith="$rigRc $(< "$rigTmp/out" ) $(< "$rigTmp/err" )"
rigIndexOff
rigRunIn ws-here --agents-config-option keeper-here --select WHERE ; rigRc=$?
rigWithout="$rigRc $(< "$rigTmp/out" ) $(< "$rigTmp/err" )"
rigIndexOn
rigAssert "unchanged: a member in the current workspace answers byte for byte as with no index at all, stderr included" "$rigWith" "$rigWithout"
rigRunIn ws-here --agents-config-option magic-team --select SLACK_CHANNEL_MAGIC_TEAM ; rigRc=$?
rigAssert "magic-team as the member argument: the current workspace's channel" "$rigRc $(< "$rigTmp/out" )" "0 CHERE0001"
rigRunIn ws-here --slack-send-message --team-member keeper-here magic-team RIG-BODY
rigAssert "its send: its own token, channel and header"                      "$( rigTokens )$( rigChannel ) $( rigText )" 'rig-user-token-KHERE CHERE0001 🔧 *_keeper-here_* @herakeep (console) → this conversation.\nRIG-BODY'
rm -f "$( rigView ws-here )/magic-team"
rigRunIn ws-here --member-help --team-member keeper-here ; rigRc=$?
rigAssert "a file its help needs that this view cannot give stops the help: rc 1, the file and the view it looked in named, no help printed, never an empty floor with rc 0" "$rigRc $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsKnowledge --member-help: the team's own operations cannot be read for keeper-here: $( rigView ws-here )/magic-team/magic-team.armed.md not found in the member set view $( rigView ws-here ) -- the help was not completed" ) $( rigHolding "$rigTmp/err" '# Tooling help output' ) $( rigHolding "$rigTmp/err" "can't open file" )" "1 1 0 0"
rigMemberAt ws-here magic-team
rigRunIn ws-here --member-help --team-member keeper-here ; rigRc=$?
rigAssert "accepted sibling: with the team's folder in the view again, the same help is printed" "$rigRc $( rigHolding "$rigTmp/err" '# Tooling help output' ) $( rigHelpNames "$( rigView ws-here )/keeper-here/keeper-here.armed.md" )" "0 1 1"

echo "-- 5. the dispatcher: an operation naming an invited member runs in the workspace it was called from --"
rigWorld
rigRunIn ws-here --agents-config-option keeper-there --select WHERE ; rigRc=$?
rigAssert "it reads the settings of the workspace it was called from, which holds none for it: for a key that is no system's nothing is answered, its own workspace's is not read, and stderr has no note about a workspace being changed" "$rigRc [$(< "$rigTmp/out" )] $( rigQuiet )" "0 [] 0"
rigScopeOf ws-here keeper-there 'WHERE=ws-here-for-keeper-there'
rigRunIn ws-here --agents-config-option keeper-there --select WHERE ; rigRc=$?
rigAssert "accepted sibling: a setting the workspace it was called from holds for it is the one read" "$rigRc [$(< "$rigTmp/out" )]" "0 [ws-here-for-keeper-there]"
rm -f "$rigTmp/work/ws-here/.local/.agents/keeper-there.agent.env"
rigRunIn ws-here --agents-config-option keeper-multi --select WHERE ; rigRc=$?
rigAssert "set up in two others, each holding a setting for it: neither is read"   "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigRunIn ws-there --agents-config-option keeper-here --select WHERE ; rigRc=$?
rigAssert "and the other way: called from ws-there, a member set up only in ws-here reads ws-there's, which holds none" "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigRunIn ws-here --member-help --team-member keeper-there ; rigRc=$?
rigAssert "its skillset is read from the workspace it is set up in: the help names its armed file where the tooling's directory puts it, and nothing of it under the caller's" "$rigRc $( rigHelpNames "$( rigMemberHome ws-there keeper-there )/keeper-there.armed.md" ) $( rigHolding "$rigTmp/err" "$( rigView ws-here )/keeper-there" )" "0 1 0"
rigRunIn ws-here --member-help --team-member keeper-multi ; rigRc=$?
rigAssert "set up in two others: read from its source link's workspace" "$rigRc $( rigHelpNames "$( rigMemberHome ws-third keeper-multi )/keeper-multi.armed.md" )" "0 1"
rigPre=( "MDAT_SKILLSET_ROOT=$rigTmp/home/elsewhere/members" )
rigRunIn ws-here --member-help --team-member keeper-there ; rigRc=$?
rigAssert "accepted sibling: a member set root the caller set somewhere else is kept, and read"   "$rigRc $( rigHelpNames "$rigTmp/home/elsewhere/members/keeper-there/keeper-there.armed.md" )" "0 1"
rigPre=()
rigSumThere="$( rigTreeSum ws-there )"
rigPre=( MDSC_CACHED=/stale/cache MDSC_ID_RIGSTALE=stale )
rigRunIn ws-here --slack-send-message --team-member keeper-there magic-team RIG-BODY ; rigRc=$?
rigInvitedEnv="$( rigEnvLine chat.postMessage )"
rigAssert "it is not carried: when curl was called MMDAPP was the workspace it was called from, and the tooling origin was kept" "$rigRc $( rigEnvOf chat.postMessage MMDAPP ) $( rigEnvOf chat.postMessage ORIGIN )" "0 $rigTmp/work/ws-here $MDLT_ORIGIN"
rigAssert "its team data is that workspace's own"                          "$( rigEnvOf chat.postMessage DATAROOT )" "$rigTmp/work/ws-here/.local/agents/team-data-root"
rigAssert "the member's own workspace is left as it was: nothing written under its .local" "$( rigTreeSum ws-there )" "$rigSumThere"
rigRunIn ws-here --slack-send-message --team-member keeper-here magic-team RIG-BODY
rigAssert "the environment its call ran in is, field for field, the one a member set up here gets" "$rigInvitedEnv" "$( rigEnvLine chat.postMessage )"
rigPre=()
rigRunIn ws-here --agents-config-option keeper-nowhere --select WHERE ; rigRc=$?
rigAssert "(a) a known member in no tracked workspace: named error from the dispatcher, rc 1, nothing on stdout" "$rigRc $( rigLines "$rigTmp/out" ) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --agents-config-option: member 'keeper-nowhere' is in the team members index but is present in no tracked workspace -- nothing was done." )" "1 0 1"
rigRunIn ws-here --agents-config-option keeper-gone --select WHERE ; rigRc=$?
rigAssert "(b) its workspace missing on the machine: named error, rc 1, nothing on stdout" "$rigRc $( rigLines "$rigTmp/out" ) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --agents-config-option: the workspace of member 'keeper-gone' is not present on this machine: $rigTmp/work/gone/ws-gone -- nothing was done." )" "1 0 1"
rm -f "$( rigView ws-there )/keeper-there"
rigRunIn ws-here --agents-config-option keeper-there --select WHERE ; rigRc=$?
rigAssert "(c) its skillset cannot be brought: named error saying what is missing and where it was looked for, rc 1, nothing on stdout" "$rigRc $( rigLines "$rigTmp/out" ) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --agents-config-option: member 'keeper-there' cannot be brought into the workspace this operation runs from, $rigTmp/work/ws-here: its skillset cannot be read -- nothing was done. Looked for its member directory at $( rigView ws-there )/keeper-there, in $rigTmp/work/ws-there, the workspace" )" "1 0 1"
rigMemberAt ws-there keeper-there
rigRunIn ws-here --agents-config-option keeper-there --select WHERE ; rigRc=$?
rigAssert "(c) accepted sibling: set up there again, the operation runs, here"     "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rm -f "$( rigView ws-there )/magic-team"
rigRunIn ws-here --member-help --team-member keeper-there ; rigRc=$?
rigAssert "(d) the view of its workspace lacks the team's own folder: stopped at the bring, by name, rc 1, so no reader meets a half view: no help is begun and no file is reported as one that could not be opened" "$rigRc $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsKnowledge --member-help: member 'keeper-there' cannot be brought into the workspace this operation runs from, $rigTmp/work/ws-here: the team's own folder cannot be read where its skillset is -- nothing was done. Looked for the team's directory at $( rigView ws-there )/magic-team, in $rigTmp/work/ws-there, the workspace" ) $( rigHolding "$rigTmp/err" '# Duty instructions' ) $( rigHolding "$rigTmp/err" "can't open file" )" "1 1 0 0"
rigMemberAt ws-there magic-team
rigRunIn ws-here --member-help --team-member keeper-there ; rigRc=$?
rigAssert "(d) accepted sibling: with the team's folder there again, the help is printed, read from the directory the tooling answers" "$rigRc $( rigHolding "$rigTmp/err" '# Tooling help output' ) $( rigHelpNames "$( rigMemberHome ws-there keeper-there )/keeper-there.armed.md" )" "0 1 1"
rigMemberAt gone/ws-gone magic-team ; rigMemberAt gone/ws-gone keeper-gone ; mkdir -p "$rigTmp/work/gone/ws-gone/.local/.agents" ; printf 'WHERE=ws-gone\n' > "$rigTmp/work/gone/ws-gone/.local/.agents/keeper-gone.agent.env"
mkdir -p "$rigTmp/work/ws-nolist/.local/.agents" ; rigListAdd "$rigTmp/work/ws-nolist" ; rigMemberAt ws-nolist magic-team ; rigMemberAt ws-nolist keeper-nowhere ; printf 'WHERE=ws-nolist\n' > "$rigTmp/work/ws-nolist/.local/.agents/keeper-nowhere.agent.env"
rigRunIn ws-here --agents-config-option keeper-gone --select WHERE ; rigRc=$?
rigAssert "(b) accepted sibling: with its workspace there and the member set up in it, the operation runs, here, and that workspace's setting for it is still not read" "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigRunIn ws-here --agents-config-option keeper-nowhere --select WHERE ; rigRc=$?
rigAssert "(a) accepted sibling: once its workspace is tracked and it is set up there, the same"     "$rigRc [$(< "$rigTmp/out" )]" "0 []"

echo "-- 5b. an invited member's own settings of a system the calling workspace holds none of are read from the workspace it is set up in --"
rigWorld
## keeper-there holds settings of several systems in ws-there only; a system is the keys with its prefix.
rigFallbackSaid(){ ## -- how many lines of the last call's stderr say a member's own settings are read from elsewhere
	rigHolding "$rigTmp/err" "holds no settings of its own in"
}
rigScopeOf ws-there keeper-there 'WHERE=ws-there' 'SLACK_USER_TOKEN=rig-user-token-KTHERE' 'SLACK_WORKSPACE_DOMAIN=kthere.slack.invalid' 'JIRA_SITE=jira-kthere.invalid' 'JIRA_USER=kthere@rig.invalid' 'EMAIL_USER=kthere@rig.invalid'
rigSumThere="$( rigTreeSum ws-there )"
rigRunIn ws-here --agents-config-option keeper-there --select SLACK_USER_TOKEN ; rigRc=$?
rigAssert "its own setting of a system the workspace it was called from holds none of is read from the workspace it is set up in" "$rigRc [$(< "$rigTmp/out" )]" "0 [rig-user-token-KTHERE]"
rigAssert "and the tooling says so in one line: the member, each such system by its key prefix, the workspace that holds none and the one they are read from" "$( rigFallbackSaid ) $( rigHolding "$rigTmp/err" "# DistroAgentsTools --agents-config-option: member 'keeper-there' holds no settings of its own in $rigTmp/work/ws-here for SLACK_*, EMAIL_*, JIRA_* -- each is read from $rigTmp/work/ws-there, the workspace it is set up in" )" "1 1"
rigRunIn ws-here --agents-config-option keeper-there --select JIRA_USER ; rigRc=$?
rigAssert "another system's the same" "$rigRc [$(< "$rigTmp/out" )]" "0 [kthere@rig.invalid]"
rigRunIn ws-here --agents-config-option keeper-there --select-default EMAIL_USER rig-default ; rigRc=$?
rigAssert "a read with a default answers that workspace's value" "$rigRc [$(< "$rigTmp/out" )]" "0 [kthere@rig.invalid]"
rigRunIn ws-here --agents-config-option keeper-there --select-default EMAIL_SMTP_HOST rig-default ; rigRc=$?
rigAssert "and the default where that workspace holds the system but not the key" "$rigRc [$(< "$rigTmp/out" )]" "0 [rig-default]"
rigRunIn ws-here --agents-config-option keeper-there --select SLACK_BOT_TOKEN ; rigRc=$?
rigAssert "a key its own workspace lacks is none: the system is read there, whole, and nothing of this workspace's team is put in its place" "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigRunIn ws-here --agents-config-option keeper-there --select CONFLUENCE_SITE ; rigRc=$?
rigAssert "a system neither workspace holds for it is none, and is not in the line" "$rigRc [$(< "$rigTmp/out" )] $( rigHolding "$rigTmp/err" 'CONFLUENCE_' )" "0 [] 0"
rigRunIn ws-here --agents-config-option keeper-there --select WHERE ; rigRc=$?
rigAssert "a key that is no system's is never read from there, though that workspace holds it" "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigRunIn ws-here --agents-config-option keeper-there --select-all ; rigRc=$?
rigAssert "the listing of a scope is the calling workspace's own, which holds none" "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigAssert "the member's own workspace is only read: nothing written under its .local" "$( rigTreeSum ws-there )" "$rigSumThere"
rigScopeOf ws-here keeper-there 'JIRA_SITE=jira-khere.invalid'
rigRunIn ws-here --agents-config-option keeper-there --select JIRA_SITE ; rigRc=$?
rigAssert "system by system: one setting of a system held here, and that system is read here" "$rigRc [$(< "$rigTmp/out" )]" "0 [jira-khere.invalid]"
rigRunIn ws-here --agents-config-option keeper-there --select JIRA_USER ; rigRc=$?
rigAssert "alone, what it lacks here too: no credential is put together from two workspaces" "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigRunIn ws-here --agents-config-option keeper-there --select SLACK_USER_TOKEN ; rigRc=$?
rigAssert "while a system this workspace still holds none of is read from its own workspace as before, and the line names those systems only" "$rigRc [$(< "$rigTmp/out" )] $( rigHolding "$rigTmp/err" "for SLACK_*, EMAIL_* -- each is read from $rigTmp/work/ws-there" )" "0 [rig-user-token-KTHERE] 1"
rigRunIn ws-here --agents-config-option keeper-there --upsert SLACK_CONVERSATIONS CHERE0001
rigRunIn ws-here --agents-config-option keeper-there --select SLACK_USER_TOKEN ; rigRc=$?
rigAssert "a setting written for it is written here, never there, and from then on its system is this workspace's" "$rigRc [$(< "$rigTmp/out" )] $( rigHolding "$rigTmp/work/ws-here/.local/.agents/keeper-there.agent.env" 'SLACK_CONVERSATIONS=CHERE0001' ) $( rigHolding "$rigTmp/work/ws-there/.local/.agents/keeper-there.agent.env" 'SLACK_CONVERSATIONS' )" "0 [] 1 0"
rm -f "$rigTmp/work/ws-here/.local/.agents/keeper-there.agent.env"
rigScopeOf ws-there keeper-multi 'WHERE=ws-there' 'SLACK_USER_TOKEN=rig-user-token-MULTITHERE'
rigScopeOf ws-third keeper-multi 'WHERE=ws-third' 'SLACK_USER_TOKEN=rig-user-token-MULTITHIRD'
rigRunIn ws-here --agents-config-option keeper-multi --select SLACK_USER_TOKEN ; rigRc=$?
rigAssert "set up in two others: from the workspace it is set up in by the resolver's answer, its source link" "$rigRc [$(< "$rigTmp/out" )] $( rigHolding "$rigTmp/err" "each is read from $rigTmp/work/ws-third, the workspace it is set up in" )" "0 [rig-user-token-MULTITHIRD] 1"
rigRunIn ws-there --agents-config-option keeper-here --select SLACK_USER_TOKEN ; rigRc=$?
rigAssert "and the other way: called from ws-there, a member set up only in ws-here" "$rigRc [$(< "$rigTmp/out" )]" "0 [rig-user-token-KHERE]"
rigScopeOf ws-there keeper-both 'WHERE=ws-there' 'SLACK_USER_TOKEN=rig-user-token-KBOTHTHERE' 'JIRA_SITE=jira-kboth-there.invalid'
rigRunIn ws-here --agents-config-option keeper-both --select JIRA_SITE ; rigRc=$?
rigAssert "never for a member set up here: a system this workspace holds none of for it is none, though another workspace it is set up in holds it, and nothing is said" "$rigRc [$(< "$rigTmp/out" )] $( rigFallbackSaid )" "0 [] 0"
rigRunIn ws-third --agents-config-option magic-team --select SLACK_WORKSPACE_DOMAIN ; rigRc=$?
rigAssert "never for the team's own settings: a workspace whose magic-team scope lacks one answers none, whatever the others hold" "$rigRc [$(< "$rigTmp/out" )] $( rigFallbackSaid )" "0 [] 0"
rigRunIn ws-here --agents-config-option keeper-unknown --select SLACK_USER_TOKEN ; rigRc=$?
rigAssert "never for a name the index does not know" "$rigRc [$(< "$rigTmp/out" )] $( rigFallbackSaid )" "0 [] 0"
rigRunIn ws-here --slack-send-message --team-member keeper-there magic-team RIG-BODY ; rigRc=$?
rigAssert "a whole operation says it once, however many settings it reads on the way" "$rigRc $( rigFallbackSaid ) $( rigHolding "$rigTmp/err" "# DistroAgentsSlack --slack-send-message: member 'keeper-there' holds no settings of its own in $rigTmp/work/ws-here for SLACK_*, EMAIL_*, JIRA_*" )" "0 1 1"
rigPre=( "MDAT_SKILLSET_ROOT=$( rigView ws-there )" )
rigRunIn ws-here --slack-send-message --team-member keeper-there magic-team RIG-BODY ; rigRc=$?
rigAssert "and inside its own session, which already reads its member set root, a call does not say it again, and reads the same" "$rigRc $( rigFallbackSaid ) $( rigTokens )" "0 0 rig-user-token-KTHERE "
rigPre=()
rigRunIn ws-here --slack-send-message --team-member keeper-here magic-team RIG-BODY ; rigRc=$?
rigAssert "control: nothing is said for a member set up here" "$rigRc $( rigFallbackSaid ) $( rigTokens )" "0 0 rig-user-token-KHERE "
rigWorld

echo "-- 6. one run, one process: an invited member's operation resolves its folder for itself and is never re-run --"
rigWorld
rigTraceIn ws-here --agents-config-option keeper-there --select WHERE ; rigRc=$?
rigAssert "an invited member's call runs once, in its own process: its folder is never carried in, so no second call into itself" "$rigRc [$(< "$rigTmp/out" )] $( rigHolding "$rigTmp/trace" "export MDAT_SKILLSET_ROOT=" ) $( rigHolding "$rigTmp/trace" "AgentsToolsMemberWorkspaceSkillsetBring keeper-there --agents-config-option" )" "0 [] 0 1"
rigTraceIn ws-here --agents-config-option keeper-here --select WHERE ; rigRc=$?
rigAssert "control: a member set up here is looked up once too"      "$rigRc $(< "$rigTmp/out" ) $( rigHolding "$rigTmp/trace" "export MDAT_SKILLSET_ROOT=" ) $( rigHolding "$rigTmp/trace" "AgentsToolsMemberWorkspaceSkillsetBring keeper-here --agents-config-option" )" "0 ws-here 0 1"
rigPre=( "MDAT_SKILLSET_ROOT=$( rigView ws-there )" )
rigTraceIn ws-here --agents-config-option keeper-there --select WHERE ; rigRc=$?
rigAssert "a root a caller carries decides nothing: the call runs here, its folder read from the registry, and is never re-run" "$rigRc [$(< "$rigTmp/out" )] $( rigHolding "$rigTmp/trace" "export MDAT_SKILLSET_ROOT=" ) $( rigHolding "$rigTmp/trace" "AgentsToolsMemberWorkspaceSkillsetBring keeper-there --agents-config-option" )" "0 [] 0 1"
rigPre=()
rigTraceIn ws-here --agents-config-option keeper-multi --select WHERE ; rigRc=$?
rigAssert "a member whose workspace is not the first row: no re-run under that workspace's view either" "$rigRc $( rigHolding "$rigTmp/trace" "export MDAT_SKILLSET_ROOT=" )" "0 0"
rigTraceIn ws-here --slack-send-message --team-member keeper-there magic-team RIG-BODY ; rigRc=$?
rigAssert "a send, whose stub reaches its implementation and the Slack call under it by the same door: no re-run, one post" "$rigRc $( rigHolding "$rigTmp/trace" "export MDAT_SKILLSET_ROOT=" ) $( rigHolding "$rigTmp/calls" "chat.postMessage " )" "0 0 1"

echo "-- 7. an invited member talks in the Slack of the workspace it was called from, under its own identity --"
## The channel and bot are the calling workspace's; the member's own identity and name row come from its workspace.
rigBotOnce(){ ## method, args... -- one Slack operation from ws-here; how many calls of that method it made, and by which token
	rigRunIn ws-here "${@:2}"
	awk -v methodName="$1" '$1 == methodName { callCount++ ; callTokens = callTokens " " $2 ; } END { print callCount + 0 callTokens ; }' "$rigTmp/calls"
}
rigWorld
rigRunIn ws-here --slack-send-message --team-member keeper-there magic-team RIG-BODY ; rigRc=$?
rigAssert "its send goes to the team's channel of the workspace it was called from, under its own identity, which that workspace holds none of and its own does" "$rigRc $( rigTokens )$( rigChannel )" "0 rig-user-token-KTHERE CHERE0001"
rigAssert "under its own name, with the mark and alias of its row in the names registry of the workspace it is set up in: the calling workspace's registry holds no row for it" "$( rigText )" '🔧 *_keeper-there_* @therekeep (console) → this conversation.\nRIG-BODY'
rigAssert "nothing of the team of the workspace it is set up in is used: not its bot, not its channel" "$( rigHolding "$rigTmp/calls" 'bot-token-THERE' ) $( rigHolding "$rigTmp/bodies" 'CTHERE0001' )" "0 0"
rigRunIn ws-here --slack-read --team-member keeper-there magic-team --oldest 1 ; rigRc=$?
rigAssert "its read is made under the same identity"                       "$rigRc $( awk '$1 == "conversations.history" || $1 == "conversations.replies" { printf "%s ", $2 ; }' "$rigTmp/calls" )" "0 rig-user-token-KTHERE "
rigRunIn ws-here --slack-send-message --team-member keeper-multi magic-team RIG-BODY ; rigRc=$?
rigAssert "a member with no identity of its own in either workspace posts as the team bot of the workspace it was called from, in that team's channel" "$rigRc $( rigTokens )$( rigChannel )" "0 rig-bot-token-HERE CHERE0001"
rigRunIn ws-here --slack-react --team-member keeper-there CHERE0001:1.000001 eyes
rigAssert "an error says which Slack the call used and that it is the one of the workspace the operation runs in" "$( rigHolding "$rigTmp/err" "THIS CALL USED the Slack here.slack.invalid, by the settings of the workspace $rigTmp/work/ws-here (the workspace this operation runs in)" )" 1
rigAssert "and that a conversation of another Slack is not a missing bot"  "$( rigHolding "$rigTmp/err" 'check which Slack the target belongs to before reading this as a bot that is not in the channel' )" 1
rigAssert "and where the member's own Slack settings were read from, being another workspace's" "$( rigHolding "$rigTmp/err" "(the workspace this operation runs in), the member's own Slack settings read from $rigTmp/work/ws-there, the workspace it is set up in" )" 1
rigRunIn ws-here --slack-react --team-member keeper-here CHERE0001:1.000001 eyes
rigAssert "control: for a member set up here the same error names this workspace's settings and no other workspace" "$( rigHolding "$rigTmp/err" "by the settings of the workspace $rigTmp/work/ws-here (the workspace this operation runs in)" ) $( rigHolding "$rigTmp/err" "the member's own Slack settings read from" )" "1 0"
## The team's bot reacts in its own channel, so only a conversation of another Slack still ends in the error this row reads.
rigRunIn ws-here --slack-react --team-member client-nrt COTHER001:1.000001 eyes
rigAssert "nor for a client on our own organisation's side, where its own Slack settings are not read at all, wherever it is set up" "$( rigHolding "$rigTmp/err" "by the settings of the workspace $rigTmp/work/ws-here (the workspace this operation runs in)" ) $( rigHolding "$rigTmp/err" "the member's own Slack settings read from" )" "1 0"
## keeper-multi holds no identity of its own, so its calls are the bot's from the first one: a refusal is not tried again under it.
rigAssert "a member whose identity is the bot's already, told channel_not_found, reacts once" "$( rigBotOnce reactions.add --slack-react --team-member keeper-multi COTHER001:1.000001 eyes )" "1 rig-bot-token-HERE"
rigAssert "and reads that conversation once" "$( rigBotOnce conversations.history --slack-read --team-member keeper-multi COTHER001 --oldest 1 )" "1 rig-bot-token-HERE"
rigAssert "and reads a thread of it once" "$( rigBotOnce conversations.replies --slack-read --team-member keeper-multi COTHER001:1.000001 --thread )" "1 rig-bot-token-HERE"
rigAssert "and reads one message of it once" "$( rigBotOnce conversations.replies --slack-read --team-member keeper-multi COTHER001:1.000002 )" "1 rig-bot-token-HERE"
printf '%s\n' 'keeper-there 🔧 There Keeper therekeep' >> "$rigTmp/work/ws-here/.local/agents/team-members-names.registry"
rigRunIn ws-here --slack-send-message --team-member keeper-there magic-team RIG-BODY
rigAssert "accepted sibling: with a row for it in the names registry of the workspace it was called from, its header is that row's" "$( rigTokens )$( rigText )" 'rig-user-token-KTHERE 🔧 *_keeper-there_* @therekeep (console) → this conversation.\nRIG-BODY'
rigScopeOf ws-here keeper-there 'SLACK_USER_TOKEN=rig-user-token-KTHEREINHERE'
## The account id kept from the other token's send is dropped: a send that finds it differs reports that and fails once.
rm -f "$rigTmp/work/ws-here/.local/cache/comms/slack/.user-id-keeper-there.txt"
rigRunIn ws-here --slack-send-message --team-member keeper-there magic-team RIG-BODY ; rigRc=$?
rigAssert "accepted sibling: with an identity for it in the settings of the workspace it was called from, it posts under that one, and its own workspace's is not read" "$rigRc $( rigTokens )$( rigChannel ) $( rigHolding "$rigTmp/calls" 'KTHERE ' )" "0 rig-user-token-KTHEREINHERE CHERE0001 0"
rigRunIn ws-there --slack-send-message --team-member keeper-here magic-team RIG-BODY ; rigRc=$?
rigAssert "and the other way: called from ws-there, a member set up only in ws-here posts under its own identity in ws-there's channel" "$rigRc $( rigTokens )$( rigChannel )" "0 rig-user-token-KHERE CTHERE0001"
rigRunIn ws-there --slack-send-message --team-member keeper-there magic-team RIG-BODY
rigAssert "control: called from the workspace it is set up in, its own identity, channel and header there" "$( rigTokens )$( rigChannel ) $( rigText )" 'rig-user-token-KTHERE CTHERE0001 🔧 *_keeper-there_* @therekeep (console) → this conversation.\nRIG-BODY'

echo "-- 8. a client-* member is invited like any other: its operation runs in the workspace it was called from --"
rigWorld
rigRunIn ws-here --agents-config-option client-nrt --select WHERE ; rigRc=$?
rigAssert "a client set up only in another workspace reads the settings of the workspace it was called from, which holds none for it: for a key that is no system's nothing is answered, the settings of the workspace it is set up in are not read, and stderr has no note about a workspace being changed" "$rigRc [$(< "$rigTmp/out" )] $( rigQuiet )" "0 [] 0"
## The client's settings, persona row and contacts in the calling workspace, which a client send needs.
rigScopeOf ws-here client-nrt 'WHERE=ws-here' 'CLIENT_SLACK_USER_TOKEN=rig-user-token-NRTHERE' 'CLIENT_JIRA_SITE=jira-here.invalid' 'CLIENT_JIRA_USER=nrt-here@rig.invalid' 'CLIENT_JIRA_API_TOKEN=rig-jira-token-HERE'
printf '%s\n' 'magic-coordinator 🐭 Magic Vane dispatchr' >> "$rigTmp/work/ws-here/.local/agents/team-members-names.registry"
rigContactSeed "$rigTmp/work/ws-here/.local/agents/team-data-root" client-nrt rig-nrt-team CNRT00001 -
rigRunIn ws-here --agents-config-option client-nrt --select WHERE ; rigRc=$?
rigAssert "accepted sibling: a setting the workspace it was called from holds for the client is the one read" "$rigRc [$(< "$rigTmp/out" )]" "0 [ws-here]"
rigAssert "the caller's own shell keeps its MMDAPP after the call"          "$( MMDAPP="$rigTmp/work/ws-here" ; ( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$MMDAPP" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" bash -c 'bash "$1" --agents-config-option client-nrt --select WHERE > /dev/null 2>&1 ; printf "%s" "$MMDAPP"' rig-shell "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ) )" "$rigTmp/work/ws-here"
rigTraceIn ws-here --agents-config-option client-nrt --select WHERE ; rigRc=$?
rigAssert "its call runs once, in this shell: no member set root is carried into it, and no workspace is switched to" "$rigRc $(< "$rigTmp/out" ) $( rigHolding "$rigTmp/trace" "export MDAT_SKILLSET_ROOT=" ) $( LC_ALL=C grep -c "+ AgentsToolsMemberWorkspace " "$rigTmp/trace" || : )" "0 ws-here 0 0"
rigRunIn ws-here --member-help --team-member client-nrt ; rigRc=$?
rigAssert "its skillset is read from the workspace it is set up in: the help names its armed file where the tooling's directory puts it"  "$rigRc $( rigHelpNames "$( rigMemberHome ws-there client-nrt )/client-nrt.armed.md" )" "0 1"
rigSumThere="$( rigTreeSum ws-there )"
rigPre=( MDSC_CACHED=/stale/cache MDSC_ID_RIGSTALE=stale "MDAT_DATA_ROOT=$rigTmp/work/ws-here/.local/agents/team-data-root" )
rigRunIn ws-here --slack-send-message --team-member client-nrt magic-team RIG-BODY ; rigRc=$?
rigClientEnv="$( rigEnvLine chat.postMessage )"
rigAssert "its send is not carried: when curl was called MMDAPP was the workspace it was called from, the tooling origin was kept, and so was the data root the caller carried" "$rigRc $( rigEnvOf chat.postMessage MMDAPP ) $( rigEnvOf chat.postMessage ORIGIN ) $( rigEnvOf chat.postMessage DATAROOT )" "0 $rigTmp/work/ws-here $MDLT_ORIGIN $rigTmp/work/ws-here/.local/agents/team-data-root"
rigRunIn ws-here --slack-send-message --team-member keeper-here magic-team RIG-BODY
rigAssert "the environment its call ran in is, field for field, the one a member set up here gets" "$rigClientEnv" "$( rigEnvLine chat.postMessage )"
rigPre=()
rigRunIn ws-here --slack-send-message --team-member client-nrt magic-team RIG-BODY ; rigRc=$?
rigAssert "a --member- send of a client reaches our own team: the bot and the channel of the workspace it was called from" "$rigRc $( rigTokens )$( rigChannel )" "0 rig-bot-token-HERE CHERE0001"
rigAssert "under its own name, with the mark of its row in the names registry of the workspace it is set up in, its member name as its alias and never its persona's, and its metadata" "$( rigText ) $( rigHolding "$rigTmp/bodies" '"metadata"' )" '🐭 *_client-nrt_* (console) → this conversation.\nRIG-BODY 1'
rigAssert "no token the client holds was used, in either workspace, and nothing of the workspace it is set up in" "$( rigHolding "$rigTmp/calls" 'NRTHERE' ) $( rigHolding "$rigTmp/calls" 'NRTTHERE' ) $( rigHolding "$rigTmp/calls" 'token-THERE' ) $( rigHolding "$rigTmp/bodies" 'CTHERE0001' )" "0 0 0 0"
rigRunIn ws-here --client-comms-slack-send-message --team-member client-nrt CNRT00001 RIG-BODY ; rigRc=$?
rigAssert "a --client- send of the same client reaches the other organisation: the token this workspace holds for the client, the conversation named by its id" "$rigRc $( rigTokens )$( rigChannel )" "0 rig-user-token-NRTHERE CNRT00001"
rigAssert "under the names of the persona member's row in this workspace's registry, which is an invited client's row, with no client identifier and no metadata in the payload" "$( rigText ) $( rigHolding "$rigTmp/bodies" 'client-nrt' ) $( rigHolding "$rigTmp/bodies" '"metadata"' )" '🐭 *_Magic Vane_* @dispatchr → this conversation.\nRIG-BODY 0 0'
rigAssert "it ran in the workspace it was called from, and the team's bot and the other workspace's token for the client were not used" "$( rigEnvOf chat.postMessage MMDAPP ) $( rigHolding "$rigTmp/calls" 'rig-bot-token' ) $( rigHolding "$rigTmp/calls" 'NRTTHERE' )" "$rigTmp/work/ws-here 0 0"
rigAssert "the workspace the client is set up in is left as it was: nothing written under its .local" "$( rigTreeSum ws-there )" "$rigSumThere"
rigRunIn ws-here --client-comms-jira-board-list --team-member client-nrt ; rigRc=$?
rigAssert "a --client-* Jira operation runs here too: the call goes to the site this workspace's scope holds for the client, as that scope's user"  "$rigRc $( awk '$1 == "http" { print $2, $3 ; }' "$rigTmp/calls" ) $( rigEnvOf http MMDAPP )" "0 jira-here.invalid nrt-here@rig.invalid $rigTmp/work/ws-here"
rigRunIn ws-rig --client-comms-jira-board-list --team-member client-nrt
rigAssert "from a workspace the index has no row for: its own scope's site" "$( awk '$1 == "http" { print $2, $3 ; }' "$rigTmp/calls" )" "jira-rig.invalid rig@rig.invalid"
rigRunIn ws-rig --client-comms-slack-send-message --team-member client-nrt CRIG000001 RIG-BODY
rigAssert "and there its own token and row for the client" "$( rigTokens )$( rigChannel ) $( rigText )" 'rig-user-token-NRTRIG CRIG000001 🐭 *_Rig Persona_* @rigalias → this conversation.\nRIG-BODY'
rigIndexOff
rigRunIn ws-here --client-comms-jira-board-list --team-member client-nrt ; rigRc=$?
rigAssert "control: with no index the client is not invited, and is not set up here: refused, naming the member, no call made" "$rigRc $( rigLines "$rigTmp/calls" ) $( rigHolding "$rigTmp/err" "no such member skill directory: client-nrt" )" "1 0 1"
rigIndexOn
rigRunIn ws-here --intern-op-client-sweep-input-scan keeper-nowhere ; rigRc=$?
rigAssert "a --client-* operation names the same refusal for a known member in no tracked workspace" "$rigRc $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --intern-op-client-sweep-input-scan: member 'keeper-nowhere' is in the team members index but is present in no tracked workspace -- nothing was done" )" "1 1"
rigRunIn ws-here --intern-op-client-sweep-input-scan client-nrt
rigAssert "accepted sibling: a client set up in another workspace is not refused there, its own operation answers" "$( rigHolding "$rigTmp/err" "present in no tracked workspace" ) $( rigHolding "$rigTmp/err" "is not present on this machine" )" "0 0"
rm -f "$( rigView ws-there )/client-nrt"
rigRunIn ws-here --client-comms-slack-send-message --team-member client-nrt CNRT00001 RIG-BODY ; rigRc=$?
rigAssert "(c) a client whose skillset cannot be brought is stopped as any invited member is, by name, and nothing is called" "$rigRc $( rigLines "$rigTmp/calls" ) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --client-comms-slack-send-message: member 'client-nrt' cannot be brought into the workspace this operation runs from, $rigTmp/work/ws-here: its skillset cannot be read -- nothing was done." )" "1 0 1"
rigMemberAt ws-there client-nrt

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

echo "-- 9. the spawn proxy starts an invited member's session in the workspace it was called from --"
rigWorld
rigSumThere="$( rigTreeSum ws-there )"
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigAssert "the session is launched by the console of the workspace it was called from, with MMDAPP that workspace" "$rigRc $( rigLaunched )" "0 HERE=ws-here"
rigAssert "and is given no member set root: the console resolves it at its entry" "$( rigRoots HERE )" "keeper-there=unset"
rigBorrowedLine="# DistroAgentsTools --intern-op-agent-spawn-proxy: member 'keeper-there' holds no settings of its own in $rigTmp/work/ws-here for SLACK_* -- each is read from $rigTmp/work/ws-there, the workspace it is set up in"
rigAssert "the start says which of the member's settings are read from the workspace it is set up in, once" "$( rigHolding "$rigTmp/err" "$rigBorrowedLine" )" 1
rigAssert "the task text reaches that console"                              "$( grep -c -x 'RIG-TASK-TEXT' "$rigTmp/brief.HERE" 2> /dev/null || : )" 1
rigAssert "the spawn record is in the workspace it was called from, none in the member's" "$( rigSpawnedCount ws-here ) $( rigSpawnedCount ws-there )" "1 0"
rigAssert "its session thread is opened in the Slack of the workspace it was called from, by that team's bot" "$( rigTokens )$( rigChannel ) $( rigHolding "$rigTmp/calls" 'token-THERE' )" "rig-bot-token-HERE CHERE0001 0"
rigAssert "the member's own workspace is left as it was: no record, no sandbox, no registry, no send log, no temp" "$( rigTreeSum ws-there )" "$rigSumThere"
rigPre=( "MDAT_SKILLSET_ROOT=$( rigView ws-there )" )
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigPre=()
rigAssert "a start made inside that member's own session does not say it again" "$rigRc $( rigHolding "$rigTmp/err" "$rigBorrowedLine" )" "0 0"
rigSpawnIn ws-here keeper-here ; rigRc=$?
rigAssert "control: a member set up here is launched here, given no member set root, as before" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-here=unset"
rigSpawnIn ws-here keeper-unknown ; rigRc=$?
rigAssert "a member the index does not know is launched here, given no member set root, as before" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-unknown=unset"
rigSpawnIn ws-rig keeper-there ; rigRc=$?
rigAssert "from a workspace the index has no row for: launched there, given no member set root" "$rigRc $( rigLaunched ) $( rigRoots RIG )" "0 RIG=ws-rig keeper-there=unset"
rigSpawnIn ws-here keeper-multi ; rigRc=$?
rigAssert "a member set up in two others: launched here, given no member set root" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-multi=unset"
rigSpawnIn ws-there keeper-here ; rigRc=$?
rigAssert "and the other way: called from ws-there, a member set up only in ws-here is launched in ws-there, given no member set root" "$rigRc $( rigLaunched ) $( rigRoots THERE )" "0 THERE=ws-there keeper-here=unset"
rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigSpawnIn ws-here keeper-nowhere ; rigRc=$?
rigAssert "(a) a known member in no tracked workspace: rc 1, nothing launched, no record, named error" "$rigRc [$( rigLaunched )] $(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --intern-op-agent-spawn-proxy: member 'keeper-nowhere' is in the team members index but is present in no tracked workspace -- nothing was done." )" "1 [] 0 1"
mkdir -p "$rigTmp/work/ws-nolist" ; rigListAdd "$rigTmp/work/ws-nolist"
rigSpawnIn ws-here keeper-nowhere ; rigRc=$?
rigAssert "(c) its workspace tracked and on the machine, but the member not set up in it: rc 1, nothing launched, no record, the error names what is missing and where it was looked for" "$rigRc [$( rigLaunched )] $(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --intern-op-agent-spawn-proxy: member 'keeper-nowhere' cannot be brought into the workspace this operation runs from, $rigTmp/work/ws-here: its skillset cannot be read -- nothing was done. Looked for its member directory at $( rigView ws-nolist )/keeper-nowhere, in $rigTmp/work/ws-nolist, the workspace" )" "1 [] 0 1"
rigMemberAt ws-nolist magic-team ; rigMemberAt ws-nolist keeper-nowhere
rigSpawnIn ws-here keeper-nowhere ; rigRc=$?
rigAssert "(a) (c) accepted sibling: tracked, on the machine and set up there, the same member is launched here, given no member set root, which needs no console of its own" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-nowhere=unset"
rigSpawnIn ws-here keeper-gone ; rigRc=$?
rigAssert "(b) its workspace missing on the machine: rc 1, nothing launched, named error" "$rigRc [$( rigLaunched )] $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --intern-op-agent-spawn-proxy: the workspace of member 'keeper-gone' is not present on this machine: $rigTmp/work/gone/ws-gone -- nothing was done." )" "1 [] 1"
rigMemberAt gone/ws-gone magic-team ; rigMemberAt gone/ws-gone keeper-gone
rigSpawnIn ws-here keeper-gone ; rigRc=$?
rigAssert "(b) accepted sibling: with its workspace there and the member set up in it, the same member is launched here" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-gone=unset"
rm -f "$( rigView ws-there )/magic-team"
rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigAssert "(d) the view of its workspace lacks the team's own folder: rc 1, nothing launched, no record, the error names what is missing and where it was looked for" "$rigRc [$( rigLaunched )] $(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools --intern-op-agent-spawn-proxy: member 'keeper-there' cannot be brought into the workspace this operation runs from, $rigTmp/work/ws-here: the team's own folder cannot be read where its skillset is -- nothing was done. Looked for the team's directory at $( rigView ws-there )/magic-team, in $rigTmp/work/ws-there, the workspace" )" "1 [] 0 1"
rigMemberAt ws-there magic-team
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigAssert "(d) accepted sibling: with the team's folder there again, the same spawn is launched" "$rigRc $( rigLaunched )" "0 HERE=ws-here"
chmod -x "$rigTmp/work/ws-here/DistroAgentsConsole.sh"
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigAssert "the console check is made at the workspace it was called from: not executable there is refused, naming that path" "$rigRc [$( rigLaunched )] $( rigHolding "$rigTmp/err" "DistroAgentsConsole.sh is not executable at $rigTmp/work/ws-here" )" "1 [] 1"
chmod +x "$rigTmp/work/ws-here/DistroAgentsConsole.sh"
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigAssert "accepted sibling: executable again, the same spawn is launched"  "$rigRc $( rigLaunched )" "0 HERE=ws-here"
rm -f "$rigTmp/work/ws-there/DistroAgentsConsole.sh"
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigAssert "the console of the workspace the member is set up in is not needed: nothing is started there" "$rigRc $( rigLaunched )" "0 HERE=ws-here"
rigConsole ws-there THERE
rigSpawnedBefore="$( rigSpawnedCount ws-here )" ; rigSpawnedBeforeThere="$( rigSpawnedCount ws-there )"
rigSpawnIn ws-here client-nrt ; rigRc=$?
rigAssert "a client-* member is invited like any other: launched by the console of the workspace it was called from, given no member set root" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here client-nrt=unset"
rigAssert "its session thread is opened in the Slack of the workspace it was called from, by that team's bot" "$( rigTokens )$( rigChannel ) $( rigHolding "$rigTmp/calls" 'token-THERE' )" "rig-bot-token-HERE CHERE0001 0"
rigAssert "and its record is in the workspace it was called from, none in the workspace it is set up in" "$(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $(( $( rigSpawnedCount ws-there ) - rigSpawnedBeforeThere ))" "1 0"

echo "-- 9b. a handback retry is resumed exactly as the launch was: the workspace it was called from, its session, its CLI, its member set root --"
rigWorld
## Records each start; hands back only on the proxy's retry, and mentions --cli) so a CLI service is accepted.
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/member-workspace-check.console-resumed.stub.sh" "$rigTmp/work/ws-here/DistroAgentsConsole.sh" || rigRefuse "could not install the resumed-only console"
rm -f "$rigTmp"/start.*
## Without --wait, since only that form keeps the output file the retry reads.
rigRc=0
( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" \
	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy keeper-there --spawn-cli-service rig-service --dispatch-doc:none --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT" || rigRc=$?
rigRetryLeft=30
while [ ! -s "$rigTmp/start.true" ] && [ "$rigRetryLeft" -gt 0 ] ; do sleep 1 ; rigRetryLeft=$(( rigRetryLeft - 1 )) ; done
rigAssert "a launch with no handback is retried once"                     "$rigRc $( ls "$rigTmp" | grep -c '^start\.' || : )" "0 2"
rigAssert "the retry gets the launch's own workspace, session id, session thread, CLI args and member set root" "$(< "$rigTmp/start.true" )" "$(< "$rigTmp/start.launch" )"
rigAssert "which are the workspace it was called from, the asked-for CLI and no member set root" "$( LC_ALL=C cut -d'|' -f1,4,5 "$rigTmp/start.true" 2> /dev/null | LC_ALL=C sed "s|$rigTmp/work/||g" )" "ws-here|--cli rig-service --non-interactive|unset"
rigAssert "with a session id and a session thread carried, not empty"   "$( awk -F'|' '{ print ( $2 != "" && $3 != "" ) ? "carried" : "empty" ; }' "$rigTmp/start.true" 2> /dev/null )" carried
rm -f "$rigTmp"/start.*
rigConsole ws-here HERE

echo "-- 9c. the handback retry never resumes a closed session: it runs before the close, and not at all once the session is closed --"
rigWorld
## RIG_CLOSE closes the session on its launch: record closed elsewhere, Wait DISMISSED, or an ordered ENDING.
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/member-workspace-check.console-closing.stub.sh" "$rigTmp/work/ws-here/DistroAgentsConsole.sh" || rigRefuse "could not install the closing console"
chmod +x "$rigTmp/work/ws-here/DistroAgentsConsole.sh"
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
rigRetrySpawn open ; rigRc=$?
rigAssert "control: an open session with no handback is retried once, and the retry runs while its record still says started" "$rigRc $( rigStarts )" "0 launch=spawn-started true=spawn-started"
rigAssert "control: the close comes after the retry, which handed back, so nothing says a handback is missing: no box, and no message in the session thread" "$( [ ! -s "$rigTmp/record.path" ] || sed -n '/^status: / { s///p ; q ; }' "$(< "$rigTmp/record.path" )" 2> /dev/null ) $( rigHolding "$rigTmp/bodies" 'none posted' ) $( rigHolding "$rigTmp/bodies" 'posted no handback' )" "spawn-succeeded 0 0"
rigAssert "the record it closes is the calling workspace's own"           "$( LC_ALL=C sed "s|$rigTmp/work/||" "$rigTmp/record.path" 2> /dev/null | LC_ALL=C cut -d/ -f1-4 )" "ws-here/.local/agents/spawned"
for rigCloseMode in record dismissed ending ; do
	rigRetrySpawn "$rigCloseMode" ; rigRc=$?
	case "$rigCloseMode" in
		record) rigCloseWhat="its record closed by another closer" rigClosedStatus=spawn-ended-without-close ;;
		dismissed) rigCloseWhat="its Wait returned DISMISSED" rigClosedStatus=spawn-succeeded ;;
		ending) rigCloseWhat="an ordered ENDING recorded" rigClosedStatus=spawn-succeeded ;;
	esac
	[ "$rigCloseMode" = record ] || rigAssert "control ($rigCloseMode): the session had a transcript to record its ending in" "$( cat "$rigTmp/transcript.seen" 2> /dev/null || printf no )" yes
	rigAssert "a closed session ($rigCloseWhat) is not resumed: launched once, never retried" "$rigRc $( rigStarts )" "0 launch=spawn-started true=none"
	## This workspace has no event-track conversation, so no tracking box is made: the session thread is told, in a message.
	rigAssert "instead ($rigCloseMode): the session thread is told the handback is missing, the reason is logged, and the close still runs" "$( [ "$( rigHolding "$rigTmp/bodies" 'posted no handback' )" -gt 0 ] && printf told || printf silent ) $( rigHolding "$rigTmp/bodies" 'none posted' ) $( rigHolding "$( sed -n '/^OUTPUT_FILE=/ { s///p ; q ; }' "$rigTmp/out" )" 'no handback retry for spawn' ) $( [ ! -s "$rigTmp/record.path" ] || sed -n '/^status: / { s///p ; q ; }' "$(< "$rigTmp/record.path" )" 2> /dev/null )" "told 0 1 $rigClosedStatus"
done
rm -f "$rigTmp"/start.* "$rigTmp/record.path" "$rigTmp/transcript.seen"
rigConsole ws-here HERE

echo "-- 9d. the three workspaces of a run are on its record, its dispatch item and its start post --"
rigWorld
## A start post goes out only where the workspace has a tracking conversation: set for this section alone.
printf 'SLACK_CHANNEL_EVENT_TRACK=CTRACK0001\n' >> "$rigTmp/work/ws-here/.local/.agents/magic-team.agent.env"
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
rigSpawnIn ws-here keeper-there ; rigRc=$?
rigAssert "an invited member's record: executed and paid by the workspace it was called from, its member's the one it is set up in, each line once" "$rigRc $( rigThree "$( rigRecordOf ws-here keeper-there )" )" "0 ws-here/ws-here/ws-there 1/1/1"
rigAssert "and the record's own workspace is still the one it is kept in" "$( sed -n 's/^workspace: //p' "$( rigRecordOf ws-here keeper-there )" )" "ws-here"
rigAssert "its start post says the member's workspace, after where it runs, and no paying workspace, which is the one it runs from" "$( rigStartContext )" "🖥 <host> / ws-here · started: <date> · member's: ws-there"
rigSpawnIn ws-here keeper-here ; rigRc=$?
rigAssert "control: a member set up here has all three one workspace, and they are written all the same" "$rigRc $( rigThree "$( rigRecordOf ws-here keeper-here )" )" "0 ws-here/ws-here/ws-here 1/1/1"
rigAssert "and its start post says its workspace once: neither the member's nor a paying one" "$( rigStartContext )" "🖥 <host> / ws-here · started: <date>"
rigSpawnIn ws-here keeper-multi ; rigRc=$?
rigAssert "a member set up in two others: its member's workspace is the one its skillset is read from" "$rigRc $( rigThree "$( rigRecordOf ws-here keeper-multi )" )" "0 ws-here/ws-here/ws-third 1/1/1"
rigSpawnIn ws-there keeper-here ; rigRc=$?
rigAssert "and the other way: called from ws-there, a member set up only in ws-here" "$rigRc $( rigThree "$( rigRecordOf ws-there keeper-here )" )" "0 ws-there/ws-there/ws-here 1/1/1"
rigSpawnDocIn ws-here keeper-there --dispatch-doc:create ; rigRc=$?
rigAssert "the dispatch item a spawn creates carries the same three" "$rigRc $( rigThree "$( find "$rigTmp/work/ws-here/.local/agents/team-data-root/board" -name 'dispatch-*.md' 2> /dev/null | tail -n 1 )" )" "0 ws-here/ws-here/ws-there 1/1/1"
printf -- '---\ntype: task\n---\n\nRIG-BOARD-ITEM-TEXT\n' | rigOwnerWs="$rigTmp/work/ws-here" rigOwnerData="$rigTmp/work/ws-here/.local/agents/team-data-root" rigOwnerBoardPut backlog task-rig-three.md
rigSpawnDocIn ws-here keeper-there --from-board task-rig-three.md --dispatch-doc:reuse ; rigRc=$?
rigAssert "a tracking item a spawn reuses is given them at its start mark, its own text kept" "$rigRc $( rigThree "$rigTmp/work/ws-here/.local/agents/team-data-root/board/backlog/task-rig-three.md" ) $( rigHolding "$rigTmp/work/ws-here/.local/agents/team-data-root/board/backlog/task-rig-three.md" 'RIG-BOARD-ITEM-TEXT' )" "0 ws-here/ws-here/ws-there 1/1/1 1"
rigSpawnDocIn ws-here keeper-there --from-board task-rig-three.md --dispatch-doc:reuse ; rigRc=$?
rigAssert "and a second spawn on the same item writes each once more over the first, never a second line" "$rigRc $( rigThree "$rigTmp/work/ws-here/.local/agents/team-data-root/board/backlog/task-rig-three.md" )" "0 ws-here/ws-here/ws-there 1/1/1"
rigAssert "control: a record with none of the three is told apart" "$( printf 'owner: rig\n' > "$rigTmp/three.none" ; rigThree "$rigTmp/three.none" )" "// 0/0/0"

echo "-- 9e. the workspace that pays: spawn settings are the calling workspace's, unless another known one is named for every spawn, for one member, or for one task --"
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
rigPayWorld
rigSpawnIn ws-here keeper-here ; rigRc=$?
rigAssert "nothing named: the console's own reads answer from the workspace we run from, and the record says it pays" "$rigRc $( rigPaid ) $( rigThree "$( rigRecordOf ws-here keeper-here )" )" "0 here/here/here/here ws-here/ws-here/ws-here 1/1/1"
rigAssert "and its start post names no paying workspace" "$( rigStartContext )" "🖥 <host> / ws-here · started: <date>"
rigPayWorld
rigSumThere="$( rigTreeSum ws-there )"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace ws-there ; rigRc=$?
rigAssert "one task (--spawn-settings-workspace): its CLI service, tier and credential are read from the workspace named, and a setting that is no spawn setting still from the one we run from" "$rigRc $( rigPaid )" "0 there/there/there/here"
rigAssert "the session is still started here, on this workspace's view, by this workspace's console" "$( rigLaunched ) $( sed -n 's/^owner: //p' "$( rigRecordOf ws-here keeper-here )" )" "HERE=ws-here keeper-here"
rigAssert "its record is kept here and says which workspace pays, and the CLI resolved there" "$( rigSpawnedCount ws-here ) $( rigSpawnedCount ws-there ) $( rigThree "$( rigRecordOf ws-here keeper-here )" ) $( sed -n 's/^cli: //p' "$( rigRecordOf ws-here keeper-here )" )" "1 0 ws-here/ws-there/ws-here 1/1/1 grok"
rigAssert "its session thread and its tracking posts are this workspace's own Slack, by this team's bot" "$( awk '$1 == "chat.postMessage" { print $2 ; }' "$rigTmp/calls" | LC_ALL=C sort -u | LC_ALL=C tr '\n' ' ' )$( rigChannel ) $( rigHolding "$rigTmp/calls" 'token-THERE' )" "rig-bot-token-HERE CHERE0001 0"
rigAssert "its start post says the paying workspace, after where it runs" "$( rigStartContext )" "🖥 <host> / ws-here · started: <date> · paying: ws-there"
rigAssert "the workspace that pays is only read: nothing is written under its .local" "$( rigTreeSum ws-there )" "$rigSumThere"
rigSpawnIn ws-here keeper-there --spawn-settings-workspace ws-third ; rigRc=$?
rigAssert "an invited member paid from a third workspace: three workspaces, three names" "$rigRc $( rigPaid ) $( rigThree "$( rigRecordOf ws-here keeper-there )" )" "0 third/third/third/here ws-here/ws-third/ws-there 1/1/1"
rigAssert "and its start post says both" "$( rigStartContext )" "🖥 <host> / ws-here · started: <date> · member's: ws-there · paying: ws-third"
rigPayWorld
rigScopeOf ws-here keeper-here 'WHERE=ws-here' 'SLACK_USER_TOKEN=rig-user-token-KHERE' 'SPAWN_SETTINGS_WORKSPACE=ws-third'
rigSpawnIn ws-here keeper-here ; rigRc=$?
rigAssert "one member (SPAWN_SETTINGS_WORKSPACE in its own scope here): its spawns are paid from the workspace named" "$rigRc $( rigPaid ) $( rigThree "$( rigRecordOf ws-here keeper-here )" )" "0 third/third/third/here ws-here/ws-third/ws-here 1/1/1"
rigSpawnIn ws-here keeper-both ; rigRc=$?
rigAssert "control: another member's spawn is not" "$rigRc $( rigPaid ) $( rigThree "$( rigRecordOf ws-here keeper-both )" )" "0 here/here/here/here ws-here/ws-here/ws-here 1/1/1"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace ws-there ; rigRc=$?
rigAssert "the task's own naming goes before the member's" "$rigRc $( rigPaid )" "0 there/there/there/here"
rigPayTeam ws-here ws-there
rigSpawnIn ws-here keeper-both ; rigRc=$?
rigAssert "every spawn (SPAWN_SETTINGS_WORKSPACE in the magic-team scope here): a member with no naming of its own is paid from the workspace named" "$rigRc $( rigPaid ) $( rigThree "$( rigRecordOf ws-here keeper-both )" )" "0 there/there/there/here ws-here/ws-there/ws-here 1/1/1"
rigSpawnIn ws-here keeper-here ; rigRc=$?
rigAssert "the member's own naming goes before the workspace's" "$rigRc $( rigPaid )" "0 third/third/third/here"
rigSpawnIn ws-here keeper-both --spawn-settings-workspace ws-here ; rigRc=$?
rigAssert "and a task naming the workspace we run from is paid by it, whatever is named for every spawn" "$rigRc $( rigPaid ) $( rigStartContext )" "0 here/here/here/here 🖥 <host> / ws-here · started: <date>"
rigRunIn ws-here --agents-config-option magic-team --select SPAWN_CLI_SERVICE ; rigRc=$?
rigAssert "named for every spawn, any read of a spawn setting here follows, not a spawn's alone: the CLI service" "$rigRc $(< "$rigTmp/out" )" "0 grok"
rigRunIn ws-here --agents-config-option magic-team --select-default HARNESS_MODEL_MAIN rig-default ; rigRc=$?
rigAssert "a read with a default follows too" "$rigRc $(< "$rigTmp/out" )" "0 tier-there"
rigRunIn ws-here --agents-config-option magic-team --select SPAWN_SETTINGS_WORKSPACE
rigAssert "the naming itself is this workspace's own, and so is every setting that is no spawn setting: the team's bot token, a web prefix" "$(< "$rigTmp/out" ) $( rigRunIn ws-here --agents-config-option magic-team --select SLACK_BOT_TOKEN ; cat "$rigTmp/out" ) $( rigRunIn ws-here --agents-config-option magic-team --select WEB_ALLOW_PREFIXES ; cat "$rigTmp/out" )" "ws-there rig-bot-token-HERE https://here.invalid/"
rigRunIn ws-here --agents-config-option keeper-here --select SPAWN_CLI_SERVICE ; rigRc=$?
rigAssert "and a member's scope is never read from the workspace that pays" "$rigRc [$(< "$rigTmp/out" )]" "0 []"
rigPayTeam ws-there ws-third
rigSpawnIn ws-here keeper-both ; rigRc=$?
rigAssert "the workspace named is read itself, never the one it names in turn" "$rigRc $( rigPaid )" "0 there/there/there/here"
rigPayWorld
rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace ws-nowhere ; rigRc=$?
rigAssert "a task naming a workspace this machine does not know: rc 1, nothing launched, no record, the name and where it was given said" "$( rigPayRefused ) $( rigHolding "$rigTmp/err" "⛔ ERROR: 'ws-nowhere' is named to pay for this spawn of keeper-here (--spawn-settings-workspace), and no workspace this machine knows has that name ($rigTmp/home/.agents/magic-team) -- nothing was started." )" "1 [] 0 1"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace "$rigTmp/work/ws-there" ; rigRc=$?
rigAssert "a path is no name: refused the same way" "$( rigPayRefused ) $( rigHolding "$rigTmp/err" "that is no workspace name, which is the last segment of its path -- nothing was started." )" "1 [] 0 1"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace ws-gone ; rigRc=$?
rigAssert "a known workspace that is not on this machine: refused, its path said" "$( rigPayRefused ) $( rigHolding "$rigTmp/err" "the workspace of that name is not present on this machine ($rigTmp/work/gone/ws-gone) -- nothing was started." )" "1 [] 0 1"
mkdir -p "$rigTmp/work/decoy/ws-third" ; rigListAdd "$rigTmp/work/decoy/ws-third"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace ws-third ; rigRc=$?
rigAssert "a name two known workspaces have: refused, both said" "$( rigPayRefused ) $( rigHolding "$rigTmp/err" "several workspaces this machine knows have that name ($rigTmp/work/ws-third, $rigTmp/work/decoy/ws-third) -- nothing was started." )" "1 [] 0 1"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace ws-there ; rigRc=$?
rigAssert "accepted sibling: a name one known workspace has, on this machine, is paid from" "$rigRc $( rigPaid )" "0 there/there/there/here"
## The places list and the known-workspaces registry both name a tracked workspace, which is no ambiguity.
printf 'ws-there\t%s\n' "$rigTmp/work/ws-there" >> "$rigTmp/home/.agents/magic-team/directories.registry"
rigSpawnIn ws-here keeper-here --spawn-settings-workspace ws-there ; rigRc=$?
rigAssert "the same path named by both lists: one workspace, and it is paid from" "$rigRc $( rigPaid )" "0 there/there/there/here"
rigScopeOf ws-here keeper-both 'WHERE=ws-here' 'SPAWN_SETTINGS_WORKSPACE=ws-nowhere'
rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigSpawnIn ws-here keeper-both ; rigRc=$?
rigAssert "a member's own naming of an unknown workspace: refused, the member's scope said" "$( rigPayRefused ) $( rigHolding "$rigTmp/err" "'ws-nowhere' is named to pay for this spawn of keeper-both (SPAWN_SETTINGS_WORKSPACE in the keeper-both scope), and no workspace this machine knows has that name" )" "1 [] 0 1"
rigPayTeam ws-here ws-nowhere
rigSpawnIn ws-here keeper-multi ; rigRc=$?
rigAssert "the workspace's own naming of an unknown workspace: refused, the magic-team scope said, and never paid here in silence" "$( rigPayRefused ) $( rigHolding "$rigTmp/err" "⛔ ERROR: DistroAgentsTools: 'ws-nowhere' is named to pay for every spawn of $rigTmp/work/ws-here (SPAWN_SETTINGS_WORKSPACE in its magic-team scope), and no workspace this machine knows has that name" ) $( rigHolding "$rigTmp/err" "the workspace that pays for this spawn of keeper-multi could not be settled -- nothing was started" )" "1 [] 0 1 1"
rigRunIn ws-here --agents-config-option magic-team --select SPAWN_CLI_SERVICE ; rigRc=$?
rigAssert "and a plain read of a spawn setting fails by the same message rather than answer this workspace's" "$rigRc [$(< "$rigTmp/out" )] $( rigHolding "$rigTmp/err" "'ws-nowhere' is named to pay for every spawn of $rigTmp/work/ws-here" )" "1 [] 1"
rigSpawnIn ws-here keeper-multi --spawn-settings-workspace ws-there ; rigRc=$?
rigAssert "accepted sibling: a task that names a known workspace is paid from it, the workspace's own naming not looked at" "$rigRc $( rigPaid )" "0 there/there/there/here"
rigPayTeamOff ws-here
## A spawn from inside a session paid elsewhere inherits that payer until one names its own.
rigRc=0
( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" MDAT_SPAWN_SETTINGS_WORKSPACE="$rigTmp/work/ws-third" \
	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy keeper-multi --dispatch-doc:none --wait --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT" || rigRc=$?
rigAssert "a spawn made from a session paid from elsewhere inherits that payer: nothing named for it, so the workspace that paid its session pays" "$rigRc $( rigPaid )" "0 third/third/third/here"
rigAssert "and the child carries that payer, because it is another workspace than the one spawning" "$( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceCarriedPayer.awk" "$rigTmp/payer.HERE" )" 1
rigRc=0
( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" MDAT_SPAWN_SETTINGS_WORKSPACE="$rigTmp/work/ws-third" \
	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy keeper-multi --spawn-settings-workspace ws-there --dispatch-doc:none --wait --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT" || rigRc=$?
rigAssert "the flag wins over the payer the session inherited" "$rigRc $( rigPaid )" "0 there/there/there/here"
rigRc=0
( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" MDAT_SPAWN_SETTINGS_WORKSPACE="$rigTmp/work/ws-here" \
	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy keeper-multi --dispatch-doc:none --wait --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT" || rigRc=$?
rigAssert "inheriting this workspace's own path pays here and writes nothing into the child, so a spawn of it into another workspace pays there" "$rigRc $( rigPaid ) $( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceCarriedPayer.awk" "$rigTmp/payer.HERE" )" "0 here/here/here/here 0"
## A refused spawn starts no console: what an earlier one left is cleared, or it reads as this one's.
rm -f "$rigTmp"/launched.*
rigRc=0
( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" MDAT_SPAWN_SETTINGS_WORKSPACE="$rigTmp/work/gone/ws-gone" \
	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy keeper-multi --dispatch-doc:none --wait --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT" || rigRc=$?
rigAssert "a payer inherited that is no directory refuses the spawn, as every other rung refuses a payer it cannot resolve" "$rigRc [$( rigLaunched )] $( rigHolding "$rigTmp/err" "$rigTmp/work/gone/ws-gone' is the payer this spawn of keeper-multi inherited (MDAT_SPAWN_SETTINGS_WORKSPACE), and it is no directory on this machine -- nothing was started." )" "1 [] 1"
rigPayWorld
rm -f "$rigTmp"/paid.*
rigRc=0
( cd "$rigTmp/work/ws-here" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_HANDBACK=resume-only \
	bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-op-agent-spawn-proxy keeper-here --spawn-settings-workspace ws-there --dispatch-doc:none --context rig-ws-invited ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT" || rigRc=$?
rigRetryLeft=30
while [ ! -s "$rigTmp/paid.HERE.true" ] && [ "$rigRetryLeft" -gt 0 ] ; do sleep 1 ; rigRetryLeft=$(( rigRetryLeft - 1 )) ; done
rigAssert "a launch with no handback is retried once, paid from the same workspace as the launch" "$rigRc $( rigPaid launch ) $( rigPaid true )" "0 there/there/there/here there/there/there/here"
sleep 3
rm -f "$rigTmp"/paid.*
rigConsole ws-here HERE

echo "-- 10. --spawn-session, a read of the team data and the root harness --"
rigSessionIn(){ ## workspace, args... -- --spawn-session from that workspace
	: > "$rigTmp/calls" ; : > "$rigTmp/envs" ; : > "$rigTmp/bodies" ; rm -f "$rigTmp"/launched.* "$rigTmp"/roots.* "$rigTmp"/brief.*
	( cd "$rigTmp/work/$1" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/$1" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --spawn-session "${@:2}" ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-TASK-TEXT"
}
rigWorld
## The default routine is a coworking one, so each member's session also seats a magic-coordinator: two starts a member.
rigSessionIn ws-here --routine-default keeper-there ; rigRc=$? ; rigSettle HERE ; rigSettleCount HERE 2
rigAssert "a session for an invited member is launched in the workspace it was called from, given no member set root" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-there=unset magic-coordinator=unset"
rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigSessionIn ws-here --routine-default keeper-there keeper-here ; rigRc=$? ; rigSettle HERE ; rigSettleCount HERE 4
rigAssert "two members, one invited and one set up here: both launched here, each given no member set root" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-here=unset keeper-there=unset magic-coordinator=unset magic-coordinator=unset"
rigAssert "and the records of both are the calling workspace's, none in the other"          "$(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $( rigSpawnedCount ws-there )" "4 0"
rigSessionIn ws-here --routine-default keeper-nowhere ; rigRc=$?
rigAssert "a member whose directory is nowhere on this machine is no team member here: refused by name, nothing launched"  "$rigRc [$( rigLaunched )] $( rigHolding "$rigTmp/err" "spawn-session: ⛔ ERROR: no such team member: keeper-nowhere" )" "1 [] 1"
mkdir -p "$rigTmp/work/ws-nolist" ; rigMemberAt ws-nolist magic-team ; rigMemberAt ws-nolist keeper-nowhere
rigSessionIn ws-here --routine-default keeper-nowhere ; rigRc=$?
rigAssert "(a) set up in a workspace that is not tracked: refused by the resolver's message, nothing launched"  "$rigRc [$( rigLaunched )] $(( $( rigHolding "$rigTmp/out" "present in no tracked workspace -- nothing was done" ) + $( rigHolding "$rigTmp/err" "present in no tracked workspace -- nothing was done" ) ))" "1 [] 1"
rigListAdd "$rigTmp/work/ws-nolist"
rigSessionIn ws-here --routine-default keeper-nowhere ; rigRc=$? ; rigSettle HERE ; rigSettleCount HERE 2
rigAssert "(a) accepted sibling: once that workspace is tracked, the same member is launched here, given no member set root" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-nowhere=unset magic-coordinator=unset"
rigSessionIn ws-here --routine-default keeper-here ; rigRc=$? ; rigSettle HERE ; rigSettleCount HERE 2
rigAssert "control: a member set up here is launched here"                 "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here keeper-here=unset magic-coordinator=unset"
## A member that cannot be brought, named after one that can: the check of every member comes before the first start.
rm -f "$( rigView ws-there )/magic-team"
rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigSessionIn ws-here --routine-default keeper-here keeper-there ; rigRc=$? ; rigSettle
rigAssert "a good member first and one that cannot be brought second: nothing is started, no record, named error" "$rigRc [$( rigLaunched )] $(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $( rigHolding "$rigTmp/err" "spawn-session: member 'keeper-there' cannot be brought into the workspace this operation runs from" )" "1 [] 0 1"
rigMemberAt ws-there magic-team
for rigNoteWs in there here ; do
	for rigNoteMember in keeper-there keeper-here keeper-pre ; do
		printf -- '---\nstate: working\nsession-id: RIG-%s-SESSION\n---\nbody\n' "$rigNoteWs" | rigOwnerWs="$rigTmp/work/ws-$rigNoteWs" rigOwnerData="$rigTmp/work/ws-$rigNoteWs/.local/agents/team-data-root" rigOwnerInboxPut "$rigNoteMember" note-20260809T155000Z-rig-read.md
	done
done
rigNoteOwner(){ ## -- whose workspace the note read last is: the RIG-<w>-SESSION it holds
	LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceNoteOwner.awk" "$rigTmp/out" "$rigTmp/err"
}
rigRunIn ws-here --get-inbox-item --team-member keeper-there note-20260809T155000Z-rig-read.md
rigAssert "a read of the team data naming an invited member reads the team data of the workspace it was called from, not the member's" "$( rigNoteOwner )" "RIG-here-SESSION"
rigRunIn ws-here --get-inbox-item --team-member keeper-here note-20260809T155000Z-rig-read.md
rigAssert "control: for a member set up here it reads the same, this workspace's own"     "$( rigNoteOwner )" "RIG-here-SESSION"
rigRunIn ws-there --get-inbox-item --team-member keeper-there note-20260809T155000Z-rig-read.md
rigAssert "control: called from the member's own workspace it reads that one's"     "$( rigNoteOwner )" "RIG-there-SESSION"
rigRunIn ws-here --get-inbox-item --team-member keeper-pre note-20260809T155000Z-rig-read.md ; rigRc=$?
rigAssert "(a) a read of the team data names the same refusal"     "$rigRc $( rigHolding "$rigTmp/err" "member 'keeper-pre' is in the team members index but is present in no tracked workspace -- nothing was done" )" "1 1"
rigRootIn(){ ## workspace, args... -- --intern-root-harness from that workspace
	: > "$rigTmp/calls" ; : > "$rigTmp/envs" ; : > "$rigTmp/bodies" ; rm -f "$rigTmp"/launched.* "$rigTmp"/roots.* "$rigTmp"/brief.*
	( cd "$rigTmp/work/$1" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/$1" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-root-harness "${@:2}" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
}
printf -- '---\nexecutors: magic-coordinator\nmaintainers: magic-coordinator\nrequires-session-kind: standalone\n---\n# rig advance routine fixture\n' > "$( rigMemberHome ws-here magic-coordinator )/magic-coordinator.advance.routine.md"
rigRootIn ws-here --routine advance --non-interactive --wait ; rigRc=$? ; rigSettle HERE
rigAssert "the root harness, whose caller is the coordinator set up in the current workspace: launched there" "$rigRc $( rigLaunched ) $( rigRoots HERE )" "0 HERE=ws-here magic-coordinator=unset"
rigSpawnedBefore="$( rigSpawnedCount ws-there )" ; rigBoardBeforeThere="$( rigBoardItems ws-there )" ; rigBoardBeforeHere="$( rigBoardItems ws-here )"
rigRootIn ws-there --routine advance --non-interactive --wait ; rigRc=$? ; rigSettle THERE
rigAssert "the same from a workspace the coordinator is not set up in: it is invited, its session launched in the workspace it was asked from, given no member set root" "$rigRc $( rigLaunched ) $( rigRoots THERE )" "0 THERE=ws-there magic-coordinator=unset"
rigAssert "and the record stays in the workspace it was asked from"        "$(( $( rigSpawnedCount ws-there ) - rigSpawnedBefore ))" "1"
rigAssert "and the dispatch item and board stay in the workspace it was asked from" "$(( $( rigBoardItems ws-there ) - rigBoardBeforeThere )) $(( $( rigBoardItems ws-here ) - rigBoardBeforeHere ))" "1 0"
rigLoopIn(){ ## workspace -- --intern-main-loop --one from that workspace
	: > "$rigTmp/calls" ; : > "$rigTmp/envs" ; : > "$rigTmp/bodies" ; rm -f "$rigTmp"/launched.* "$rigTmp"/roots.* "$rigTmp"/brief.*
	( cd "$rigTmp/work/$1" && env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/$1" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-main-loop --one ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
}
rigWorld
rigLoopIn ws-here ; rigRc=$? ; rigSettle HERE
rigAssert "the main loop in the coordinator's own workspace: the iteration passes and launches no session of its own (the schedule starts what is declared)"  "$rigRc [$( rigLaunched )]" "0 []"
rigLoopIn ws-there ; rigRc=$? ; rigSettle THERE
rigAssert "the main loop in a workspace the coordinator is not set up in: the same, the iteration passes and launches no session of its own" "$rigRc [$( rigLaunched )]" "0 []"

echo "-- 11. the harness tools that name a member --"
rigToolIn(){ ## workspace the session runs in, the member set root the session was given, agent, tool, json -- one harness tool call as that agent; output in out
	: > "$rigTmp/calls" ; : > "$rigTmp/envs" ; : > "$rigTmp/bodies" ; rm -f "$rigTmp"/launched.* "$rigTmp"/roots.* "$rigTmp"/brief.*
	## A spawned session has a thread of its own, in the team's channel of the workspace it runs in.
	local toolChannel=CHERE0001 ; [ "$1" != ws-there ] || toolChannel=CTHERE0001
	## Each call is read on its own: the send operation refuses a body the session sent a moment ago, so what it kept is dropped.
	rm -f "$rigTmp/work"/*/.local/agents/sessions/*/sent.recent
	( cd "$rigTmp/work/$1" && printf '%s' "$5" | env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off HOME="$rigTmp/home" PATH="$PATH" MMDAPP="$rigTmp/work/$1" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$2" RIG_SCENARIO="$rigTmp" \
		MDAT_DATA_ROOT="$rigTmp/work/$1/.local/agents/team-data-root" MDAT_SESSION_THREAD="$toolChannel:1700000000.000100" MDAT_SPAWN_SESSION_ID="rig-session-$3" MDAT_SPAWN_AGENT="$3" MDAT_HARNESS_WAIT_TIMEOUT=1 bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsUniversalHarness.sh --intern-tool "$4" ) > "$rigTmp/out" 2> "$rigTmp/err"
}
rigSettle
rigWorld
## An invited member's session runs where it was called from, on the member's own workspace view.
rigToolIn ws-here "$( rigView ws-there )" keeper-there SendMessage '{"to":"magic-team","message":"RIG-BODY"}'
rigAssert "SendMessage as an invited member: its own identity, in the team's channel of the workspace its session runs in, and run there" "$( rigTokens )$( rigChannel ) $( rigEnvOf chat.postMessage MMDAPP | LC_ALL=C sed "s|$rigTmp/work/||" )" 'rig-user-token-KTHERE CHERE0001 ws-here'
rigToolIn ws-here "$( rigView ws-third )" keeper-multi SendMessage '{"to":"magic-team","message":"RIG-BODY"}'
rigAssert "SendMessage as an invited member with no identity of its own in either workspace: the team bot and channel of the workspace its session runs in" "$( rigTokens )$( rigChannel ) $( rigEnvOf chat.postMessage MMDAPP | LC_ALL=C sed "s|$rigTmp/work/||" )" 'rig-bot-token-HERE CHERE0001 ws-here'
rigToolIn ws-here "$( rigView ws-here )" keeper-here SendMessage '{"to":"magic-team","message":"RIG-BODY"}'
rigAssert "control: SendMessage as a member set up in the current workspace: its own token and channel" "$( rigTokens )$( rigChannel )" 'rig-user-token-KHERE CHERE0001'
rigToolIn ws-here "$( rigView ws-there )" keeper-there Wait '{"sources":"slack:magic-team","timeout":0}'
rigAssert "Wait as an invited member: the long poll ran under its own identity, and under the root of the workspace its session runs in" "$( awk '$1 ~ /^conversations/ { print $2 ; exit ; }' "$rigTmp/calls" ) $( rigEnvOf conversations.history MMDAPP | LC_ALL=C sed "s|$rigTmp/work/||" )" 'rig-user-token-KTHERE ws-here'
rigToolIn ws-here "$( rigView ws-here )" keeper-here Wait '{"sources":"slack:magic-team","timeout":0}'
rigAssert "control: Wait as a member set up in the current workspace"     "$( awk '$1 ~ /^conversations/ { print $2 ; exit ; }' "$rigTmp/calls" ) $( rigEnvOf conversations.history MMDAPP | LC_ALL=C sed "s|$rigTmp/work/||" )" 'rig-user-token-KHERE ws-here'
## Every ask to the human-owner is the calling workspace's bot post, whoever asks.
rigToolIn ws-here "$( rigView ws-there )" keeper-there AskQuestion '{"to":"human-owner","level":"scope","question":"May the rig keep its file?","wait":false}'
rigAssert "AskQuestion as an invited member that has an account of its own: every post goes to the human-owner of the workspace its session runs in, under the team bot of that workspace and none under its own account, and nothing of its own workspace's team is used" "$( rigTokens | awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceTokensSeen.awk" )$( rigChannel ) $( rigHolding "$rigTmp/calls" 'bot-token-THERE' )" 'rig-bot-token-HERE UHEREOWNER 0'
rigToolIn ws-here "$( rigView ws-third )" keeper-multi AskQuestion '{"to":"human-owner","level":"scope","question":"May the rig keep its other file?","wait":false}'
rigAssert "AskQuestion as an invited member with no account of its own in either workspace: the same, every post goes to that human-owner under the team bot of the workspace its session runs in" "$( rigTokens | awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceTokensSeen.awk" )$( rigChannel ) $( rigHolding "$rigTmp/calls" 'THERE' )" 'rig-bot-token-HERE UHEREOWNER 0'
rigToolIn ws-here "$( rigView ws-there )" keeper-there AskQuestion '{"to":"magic-team","address_to":"magic-coordinator","question":"May the rig go on?","wait":false}'
rigAssert "AskQuestion as an invited member is posted in that workspace's own conversation, under its own identity"  "$( sed -n '1p' "$rigTmp/out" ) $( rigTokens )$( rigChannel )" "ASK-RESULT: POSTED rig-user-token-KTHERE CHERE0001"
rigToolIn ws-here "$( rigView ws-there )" client-nrt SendMessage '{"to":"magic-team","message":"RIG-BODY"}'
rigAssert "SendMessage as a client set up in another workspace: a tool with no marker reaches our own team, the bot and channel of the workspace its session runs in"  "$( rigTokens )$( rigChannel ) $( rigHolding "$rigTmp/calls" 'NRT' )" 'rig-bot-token-HERE CHERE0001 0'
rigToolIn ws-here "$( rigView ws-there )" client-nrt Wait '{"sources":"slack:magic-team","timeout":0}'
rigAssert "Wait as a client set up in another workspace: the long poll ran under the token and the root of the workspace its session runs in" "$( awk '$1 ~ /^conversations/ { print $2 ; exit ; }' "$rigTmp/calls" ) $( rigEnvOf conversations.history MMDAPP | LC_ALL=C sed "s|$rigTmp/work/||" )" 'rig-bot-token-HERE ws-here'
rigSpawnedBefore="$( rigSpawnedCount ws-here )" ; rigBoardBeforeHere="$( rigBoardItems ws-here )"
rigToolIn ws-here "$( rigView ws-here )" keeper-here Agent '{"agent":"keeper-there","prompt":"RIG-TASK-TEXT"}' ; rigSettle HERE
rigAssert "Agent naming an invited member: its session is launched in the calling workspace, given no member set root"  "$( rigLaunched ) $( rigRoots HERE )" "HERE=ws-here keeper-there=unset"
rigAssert "and the spawn record is the calling workspace's"               "$(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $( rigSpawnedCount ws-there )" "1 0"
rigAssert "and so are its dispatch item and board, none in the member's workspace" "$(( $( rigBoardItems ws-here ) - rigBoardBeforeHere )) $( rigBoardItems ws-there )" "1 0"
rigToolIn ws-here "$( rigView ws-here )" keeper-here ListAgents '{"view":"sessions"}'
rigAssert "ListAgents lists the calling workspace's sessions, the spawn above included, and does not look elsewhere" "$( grep -c -E 'keeper-there|rig-' "$rigTmp/out" || : ) $( rigHolding "$rigTmp/calls" 'http' )" "1 0"
rigToolIn ws-there "$( rigView ws-here )" keeper-here ListAgents '{"view":"sessions"}'
rigAssert "from the other workspace the same call lists that workspace's own, none of the first's" "$( grep -c -E 'keeper-there|rig-' "$rigTmp/out" || : )" 0
rigToolIn ws-here "$( rigView ws-here )" keeper-here Skill '{"name":"keeper-multi"}'
rigAssert "Skill for a member set up only in other workspaces reads that member's own folder where its source is, found through the machine's index, and makes no call"  "$( rigHolding "$rigTmp/out" '# keeper-multi, set up in ws-third' ) $( rigLines "$rigTmp/calls" )" "1 0"
rigToolIn ws-here "$rigTmp/home/elsewhere/members" keeper-nowhere SendMessage '{"to":"magic-team","message":"RIG-BODY"}'
rigAssert "(a) SendMessage as a known member in no tracked workspace: refused with the named error, nothing posted" "$( rigHolding "$rigTmp/out" "⛔ ERROR: DistroAgentsSlack --slack-send-message: member 'keeper-nowhere' is in the team members index but is present in no tracked workspace -- nothing was done" ) [$( rigTokens )]" "1 []"
rigListAdd "$rigTmp/work/ws-nolist" ; mkdir -p "$rigTmp/work/ws-nolist/.local/.agents" ; rigMemberAt ws-nolist magic-team ; rigMemberAt ws-nolist keeper-nowhere ; rigScopeOf ws-nolist magic-team 'SLACK_CHANNEL_MAGIC_TEAM=CNOLIST01' 'SLACK_BOT_TOKEN=rig-bot-token-NOLIST' ; rigScopeOf ws-nolist keeper-nowhere 'SLACK_USER_TOKEN=rig-user-token-KNOWHERE'
rigToolIn ws-here "$( rigView ws-nolist )" keeper-nowhere SendMessage '{"to":"magic-team","message":"RIG-BODY"}'
rigAssert "(a) accepted sibling: tracked, present and set up there, the same call posts, in the team's channel of the workspace its session runs in, run there, under its own identity as the workspace it is set up in holds it, and nothing of that workspace's team is used" "$( rigTokens )$( rigChannel ) $( rigEnvOf chat.postMessage MMDAPP | LC_ALL=C sed "s|$rigTmp/work/||" ) $( rigHolding "$rigTmp/calls" 'NOLIST' )" 'rig-user-token-KNOWHERE CHERE0001 ws-here 0'
rigWorld

echo "-- 11b. a task's own spawn settings reach every way a task is spawned: the Agent tool, --spawn-session, a review return's restart --"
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
rigPayWorld
printf 'PRESET_CLI_SERVICE=grok-native\nPRESET_MODEL_OR_MACRO=tier-third\nXAI_API_KEY=rig-xai-third\n' > "$rigTmp/work/ws-third/.local/.agents/preset-rig-cli-third.agent.env"
rigAssert "the Agent tool declares the field beside cli_service, once, on the wire, and so in its MCP mirror, which is made from that declaration" "$( LC_ALL=C grep -o '"cli_service":{[^}]*},"settings_workspace":{"type":"string"' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsHarnessTools.json | grep -c . || : ) $( MDLT_ORIGIN="$MDLT_ORIGIN" bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsHarnessMcpMirror.sh 2> /dev/null | LC_ALL=C grep -o '"settings_workspace":{"type":"string"' | grep -c . || : )" "1 1"
rigPayClear
rigToolIn ws-here "$( rigView ws-here )" keeper-here Agent '{"agent":"keeper-both","prompt":"RIG-TASK-TEXT","settings_workspace":"ws-there","cli_service":"rig-service"}' ; rigSettle HERE
rigAssert "the Agent tool, settings_workspace and cli_service: the helper is started with the spawn settings of the workspace named, on the service named" "$( rigPaid ) [$( rigArgs )]" "-/-/-/here [--cli rig-service --non-interactive]"
rigAssert "and its record says which workspace pays and which service it was started on by name" "$( rigAsked "$( rigRecordOf ws-here keeper-both )" ) $( rigThree "$( rigRecordOf ws-here keeper-both )" )" "ws-there/rig-service ws-here/ws-there/ws-here 1/1/1"
rigPayClear
rigToolIn ws-here "$( rigView ws-here )" keeper-here Agent '{"agent":"keeper-both","prompt":"RIG-TASK-TEXT","settings_workspace":"ws-third"}' ; rigSettle HERE
rigAssert "settings_workspace alone: the service is the one configured in the workspace named, and the brief the tool puts ahead of the prompt is built for that service, a native client" "$( rigPaid ) [$( rigArgs )] $( rigBriefReader "$rigTmp/brief.HERE" ) $( rigAsked "$( rigRecordOf ws-here keeper-both )" )" "third-native/third/third/here [--cli-configured --non-interactive] native ws-third/-"
rigPayClear
rigToolIn ws-here "$( rigView ws-here )" keeper-here Agent '{"agent":"keeper-both","prompt":"RIG-TASK-TEXT"}' ; rigSettle HERE
rigAssert "control: with neither, the helper is started with this workspace's own, and its brief is built for ours" "$( rigPaid ) [$( rigArgs )] $( rigBriefReader "$rigTmp/brief.HERE" ) $( rigAsked "$( rigRecordOf ws-here keeper-both )" )" "here/here/here/here [--cli-configured --non-interactive] own ws-here/-"
rigPayClear ; rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigToolIn ws-here "$( rigView ws-here )" keeper-here Agent '{"agent":"keeper-both","prompt":"RIG-TASK-TEXT","settings_workspace":"../ws-there"}'
rigAssert "a settings_workspace that is no bare name is refused by the tool: nothing spawned, the field named" "$( rigHolding "$rigTmp/out" 'ERROR: settings_workspace must be the bare name of a workspace, the last segment of its path, got: ../ws-there. Nothing was spawned.' ) [$( rigLaunched )] $(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore ))" "1 [] 0"
rigToolIn ws-here "$( rigView ws-here )" keeper-here Agent '{"agent":"keeper-both","prompt":"RIG-TASK-TEXT","settings_workspace":"ws-nowhere"}'
rigAssert "one this machine does not know is refused by the spawn, and the tool says no helper is running and why" "$( rigHolding "$rigTmp/out" 'ERROR: the spawn failed (rc=1) and NO helper session is running.' ) $( rigHolding "$rigTmp/out" "'ws-nowhere' is named to pay for this spawn of keeper-both (--spawn-settings-workspace), and no workspace this machine knows has that name" ) [$( rigLaunched )]" "1 1 []"
rigRunIn ws-here --intern-op-spawn-prepare-brief keeper-here --routine-default --settings-workspace ws-third --context rig-ws-invited ; rigRc=$?
rigAssert "the brief on its own: built for the service of the workspace named for the one spawn it is for" "$rigRc $( rigBriefReader "$rigTmp/out" )" "0 native"
rigRunIn ws-here --intern-op-spawn-prepare-brief keeper-here --routine-default --context rig-ws-invited ; rigRc=$?
rigAssert "control: with none named, for this workspace's own" "$rigRc $( rigBriefReader "$rigTmp/out" )" "0 own"
rigPre=( "MDAT_SPAWN_SETTINGS_WORKSPACE=$rigTmp/work/ws-third" )
rigRunIn ws-here --intern-op-spawn-prepare-brief keeper-here --routine-default --context rig-ws-invited ; rigRc=$?
rigAssert "and from the payer the calling session inherited, as its spawn is: a brief asked for from a session paid from elsewhere is built for the workspace that paid it" "$rigRc $( rigBriefReader "$rigTmp/out" )" "0 native"
rigPre=()
rigScopeOf ws-here keeper-multi 'WHERE=ws-here' 'SPAWN_SETTINGS_WORKSPACE=ws-third'
rigRunIn ws-here --intern-op-spawn-prepare-brief keeper-multi --routine-default --context rig-ws-invited ; rigRc=$?
rigAssert "the member's own naming is followed by its brief as by its spawn" "$rigRc $( rigBriefReader "$rigTmp/out" )" "0 native"
rigRunIn ws-here --intern-op-spawn-prepare-brief keeper-here --routine-default --settings-workspace ws-nowhere --context rig-ws-invited ; rigRc=$?
rigAssert "a name this machine does not know refuses the brief, by the spawn's own message" "$rigRc $( rigLines "$rigTmp/out" ) $( rigHolding "$rigTmp/err" "spawn-prepare-brief: ⛔ ERROR: 'ws-nowhere' is named to pay for this spawn of keeper-here (--spawn-settings-workspace), and no workspace this machine knows has that name" )" "1 0 1"
rm -f "$rigTmp/work/ws-here/.local/.agents/keeper-multi.agent.env"
rigPayClear
rigSessionIn ws-here --routine-default --spawn-settings-workspace ws-there --spawn-cli-service rig-service keeper-both keeper-here ; rigRc=$? ; rigSettle HERE ; rigSettleCount HERE 4
sleep 3
rigAssert "--spawn-session gives both to every spawn of its call: each of its two members is started with the settings of the workspace named, on the service named" "$rigRc $( rigPaid ) [$( rigArgs )] $( rigRoots HERE | awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceRootNames.awk" )" "0 -/-/-/here [--cli rig-service --non-interactive] keeper-both keeper-here magic-coordinator magic-coordinator"
rigAssert "and both records say so" "$( rigAsked "$( rigRecordOf ws-here keeper-both )" ) $( rigAsked "$( rigRecordOf ws-here keeper-here )" )" "ws-there/rig-service ws-there/rig-service"
rigPayClear ; rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigSessionIn ws-here --routine-default --spawn-settings-workspace ws-nowhere keeper-both ; rigRc=$?
rigAssert "a workspace this machine does not know stops the call at its first spawn: rc 1, nothing launched, no record" "$rigRc [$( rigLaunched )] $(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $(( $( rigHolding "$rigTmp/out" "'ws-nowhere' is named to pay for this spawn of magic-coordinator (--spawn-settings-workspace)" ) + $( rigHolding "$rigTmp/err" "'ws-nowhere' is named to pay for this spawn of magic-coordinator (--spawn-settings-workspace)" ) ))" "1 [] 0 1"
rigSessionIn ws-here --routine-default --spawn-cli-service ; rigRc=$?
rigAssert "an option given no value is refused by name, before any spawn" "$rigRc [$( rigLaunched )] $( rigHolding "$rigTmp/err" 'spawn-session: ⛔ ERROR: --spawn-cli-service requires <cli-name>' )" "1 [] 1"
rigPayWorld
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
rigReturnItem task-rig-paid
rigSpawnDocIn ws-here keeper-here --from-board task-rig-paid.md --board-state running --dispatch-doc:reuse --spawn-settings-workspace ws-there --spawn-cli-service rig-service ; rigRc=$?
rigFirstRecord="$( rigRecordOf ws-here keeper-here )"
rigAssert "control: a task spawned with both of its own ends in review, its record saying which workspace paid and which service it was started on by name" "$rigRc $( rigAsked "$rigFirstRecord" ) $( [ -f "$rigTmp/work/ws-here/.local/agents/team-data-root/board/review/task-rig-paid.md" ] && printf in-review || printf elsewhere )" "0 ws-there/rig-service in-review"
rigReturn task-rig-paid ; rigRc=$?
rigAssert "returned, its ended session is started again, and the return is given neither" "$rigRc $( grep -c '^RETURN: restarted keeper-here on task-rig-paid, ' "$rigTmp/out" || : )" "0 1"
rigAssert "the run that replaces it is paid from the same workspace and started on the same service, both read off the record of the run it replaces" "$( rigPaid ) [$( rigArgs )]" "-/-/-/here [--cli rig-service --non-interactive]"
rigSecondRecord="$( rigRecordOf ws-here keeper-here )"
rigAssert "and its own record says the same, so a second return reads them again" "$( grep -q '^restarted-from: ' "$rigSecondRecord" && printf written-by-the-restart || printf as-the-first-left-it ) $( rigAsked "$rigSecondRecord" )" "written-by-the-restart ws-there/rig-service"
rigReturnItem task-rig-here
rigSpawnDocIn ws-here keeper-both --from-board task-rig-here.md --board-state running --dispatch-doc:reuse ; rigRc=$?
rigAssert "control: a task spawned with neither is paid by this workspace, on its configured service, and its record names no service" "$rigRc $( rigAsked "$( rigRecordOf ws-here keeper-both )" )" "0 ws-here/-"
rigPayTeam ws-here ws-third
rigReturn task-rig-here ; rigRc=$?
rigAssert "its restart is paid from the workspace that paid for it, this one, whatever has been named to pay for every spawn since, and on the service configured there now" "$rigRc $( rigPaid ) [$( rigArgs )] $( rigAsked "$( rigRecordOf ws-here keeper-both )" )" "0 here/here/here/here [--cli-configured --non-interactive] ws-here/-"
rigPayTeamOff ws-here
rigReturnItem task-rig-gone
rigSpawnDocIn ws-here keeper-multi --from-board task-rig-gone.md --board-state running --dispatch-doc:reuse --spawn-settings-workspace ws-there
sed 's/^paying-workspace: ws-there$/paying-workspace: ws-nowhere/' "$( rigRecordOf ws-here keeper-multi )" | ( rigOwnerWs="$rigTmp/work/ws-here" rigOwnerStore AgentsSpawnRecordWrite "$( rigRecordOf ws-here keeper-multi )" ) || rigRefuse "the rig's edit of the spawn record was not written"
rigSpawnedBefore="$( rigSpawnedCount ws-here )"
rigPayClear
rigRunIn ws-here --return-review --team-member magic-coordinator task-rig-gone --message "RIG-CORRECTIONS" ; rigRc=$?
rigAssert "a record naming a workspace this machine no longer knows: the session is not restarted, said with the spawn's own reason, and nothing is started on another workspace's settings in its place" "$rigRc [$( rigLaunched )] $(( $( rigSpawnedCount ws-here ) - rigSpawnedBefore )) $( grep -c "^RETURN: not restarted: the spawn of keeper-multi for task-rig-gone failed (rc 1): .*'ws-nowhere' is named to pay for this spawn of keeper-multi (--spawn-settings-workspace), and no workspace this machine knows has that name" "$rigTmp/out" || : )" "1 [] 0 1"
rigSettle
rigPayClear
rigConsole ws-here HERE

echo "-- 12. static: where a member's workspace is looked up, and not --"
rigDispatchEntry="$( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceDispatchEntry.awk" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" )"
rigAssert "control: the dispatcher's entry was cut out, up to the context include"  "$( printf '%s\n' "$rigDispatchEntry" | grep -c 'AgentsContext.UseAgentsTools.exec.include' || : )" 1
rigAssert "the entry brings once, before the context include, for every member alike: it resolves no workspace itself and has no arm of its own for a client-* member" "$( printf '%s\n' "$rigDispatchEntry" | LC_ALL=C grep -c "AgentsToolsMemberWorkspaceSkillsetBring \"\$2\" \"\$1\"" || : ) $( printf '%s\n' "$rigDispatchEntry" | grep -c "AgentsToolsMemberWorkspaceResolve \"" || : ) $( printf '%s\n' "$rigDispatchEntry" | grep -c -F -e 'client-*)' || : )" "1 0 0"
rigExclusion="$( printf '%s\n' "$rigDispatchEntry" | sed -n -e '/|\*:|\*:-\*) ;;/{' -e 's/^[[:space:]]*//' -e 's/) ;;$//' -e 'p' -e '}' || : )"
## Excluded: operations whose second word is no member, and those recording a name rather than running as it.
rigAssert "the entry's one exclusion line: the spawn proxy, the routine lock operations, the markdown merge, the MCP operations, the Decisions append, the review implementations, the directory and workspace ops, the make operations, the manager's own operations, the part calls, the session floor removal, the diagram sync, an empty second word, an option" "$rigExclusion" '--intern-op-agent-spawn-proxy:*|--intern-op-routine-lock-*:*|--intern-merge-md-files:*|--intern-mcp-*:*|--intern-op-decisions-append:*|--intern-op-review-*:*|--intern-directory-*:*|--owner-workspace-*:*|--make-*:*|--manager-*:*|--part-call:*|--session-floor-remove:*|--camunda-diagram-sync-stale:*|*:|*:-*'
rigAssert "control: a sample entry without the wrapping operations is told apart" "$( printf -- '--intern-op-agent-spawn-proxy:*|--intern-mcp-*:*|--part-call:*|*:|*:-*\n' )" "$( printf '%s' "$rigExclusion" | sed 's/--intern-op-routine-lock-[*]:[*]|//; s/--intern-merge-md-files:[*]|//; s/--intern-op-decisions-append:[*]|//; s/--intern-op-review-[*]:[*]|//; s/--intern-directory-[*]:[*]|--owner-workspace-[*]:[*]|--make-[*]:[*]|--manager-[*]:[*]|//; s/--session-floor-remove:[*]|--camunda-diagram-sync-stale:[*]|//' )"
rigAssert "an invited member's call runs whole in this shell, its folder resolved where it is read, and no root is carried into it" "$( printf '%s\n' "$rigDispatchEntry" | grep -c -F -e '( export MDAT_SKILLSET_ROOT="$memberBrought" ; DistroAgentsTools "$@" )' || : ) $( printf '%s\n' "$rigDispatchEntry" | grep -c -F -e 'AgentsToolsMemberWorkspaceSkillsetBring "$2" "$1"' || : )" "0 1"
rigAssert "no call is carried to another workspace: the entry switches to none"  "$( printf '%s\n' "$rigDispatchEntry" | grep -c 'AgentsToolsMemberWorkspace "' || : )" 0
rigAssert "the resolver is called by the bring, by what answers whether a member is invited and which workspace it is set up in, by the settings read and by the workspace-option check, and nowhere else" "$( LC_ALL=C grep -l "AgentsToolsMemberWorkspaceResolve \"" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.include "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.sh "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts"/*.sh 2> /dev/null | sed 's|.*/||' | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )" "AgentsTools.CommonOptionsCommonGiven.exec.include AgentsTools.MemberWorkspace.Resolve.decl.include AgentsTools.MemberWorkspace.SettingsConfigOptionElsewhere.decl.include AgentsTools.MemberWorkspace.decl.include "
rigAssert "the bring is called from the dispatcher entry, the common options, the client operation run, the spawn proxy, the spawn session's up-front member check, the harness and the console entry, and nowhere else" "$( LC_ALL=C grep -l "AgentsToolsMemberWorkspaceSkillsetBring \"" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.include "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.sh "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts"/*.sh 2> /dev/null | sed 's|.*/||' | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )" "AgentsConsoleShellScript.template.sh AgentsTools.ClientOperationRun.exec.include AgentsTools.CommonOptions.decl.include AgentsTools.InternOpAgentSpawnProxy.exec.include AgentsTools.SpawnSession.exec.include AgentsUniversalHarness.sh DistroAgentsTools.fn.sh "
rigAssert "the spawn proxy launches the console of the workspace it runs in, with MMDAPP set to it, and names no other workspace to start a spawn in" "$( [ "$( grep -c 'MMDAPP="\$MMDAPP".*"\$MMDAPP/DistroAgentsConsole.sh"' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SpawnConsoleLaunch.decl.include || : )" -gt 0 ] && printf launches-here || printf blind ) $( cat "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InternOpAgentSpawnProxy*.exec.include | grep -c 'spawnWorkspace' || : )" "launches-here 0"
rigAssert "which is the workspace it was called from for every member, a client-* member too: MMDAPP is never set in the file, only handed to what it starts" "$( LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceProxyScan.awk" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InternOpAgentSpawnProxy*.exec.include )" "0 0"
rigAssert "the --intern-mcp-execute workspace arm uses the shared switch function, and the include defines it once" "$( LC_ALL=C grep -c "AgentsToolsMemberWorkspace \"\$2\"" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InternMcpExecute.exec.include || : ) $( LC_ALL=C grep -c "^AgentsToolsMemberWorkspace(){" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.MemberWorkspace.decl.include || : )" "1 1"
rigAssert "the switch unsets the distro index variables, MDSC_ID by prefix"  "$( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceSwitchUnsets.awk" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.MemberWorkspace.decl.include )" 2
rigAssert "the switch never unsets the tooling origin, nor sets it to anything but the value it saved"                   "$( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceSwitchOrigin.awk" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.MemberWorkspace.decl.include )" 0
rigAssert "control: the same pattern finds an origin line in a sample"      "$( printf 'unset MDLT_ORIGIN\n' | grep -c 'MDLT_ORIGIN' || : )" 1

echo "-- 13. the member set root after a switch: a workspace's own index view holds its own members only --"
rigSwitchRoot(){ ## skillset root carried -- the root after a switch from ws-here to ws-there
	env -i MDAT_WORKSPACE_MODE=team-rig MDAT_COMMS_READER=off PATH="$PATH" MMDAPP="$rigTmp/work/ws-here" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$1" bash -c '. "$1" ; AgentsToolsMemberWorkspace "$2" ; printf "%s" "${MDAT_SKILLSET_ROOT:-}"' rig-switch "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.MemberWorkspace.decl.include "$rigTmp/work/ws-there"
}
rigAssert "a root that was the old workspace's own index view becomes the new workspace's own" "$( rigSwitchRoot "$rigTmp/work/ws-here/.local/agents/members" )" "$rigTmp/work/ws-there/.local/agents/members"
rigAssert "accepted sibling: a root set anywhere else is kept across the switch" "$( rigSwitchRoot "$rigTmp/home/elsewhere/members" )" "$rigTmp/home/elsewhere/members"
rigAssert "the spawn proxy starts every session through the console launch that unsets the member set root, which the session resolves at its entry, and hands over no member set root of its own" "$( [ "$( cat "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SpawnProxyWaitClose.exec.include | grep -c 'AgentsToolsSpawnConsoleLaunch -u MDAT_SKILLSET_ROOT' || : )" -gt 0 ] && printf unset || printf none ) $( awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/member/AgentsMemberWorkspaceBareLaunch.awk" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InternOpAgentSpawnProxy*.exec.include )" "unset 0"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ MEMBER WORKSPACE CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'MEMBER_WORKSPACE: OK (%d assertions, offline)\n' "$rigPasses"
