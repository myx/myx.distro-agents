#!/usr/bin/env bash
## Behavioural check on the project scope a spawn writes: selector words and the tracked item's `mdsc-select-projects` reach the
## dispatch document in board state running, and AgentsToolsRigItemProjectsInto reads the ids back from it.
##   1. words selecting two projects: both keys on the document, the ids once each comma-separated, and the read-back yields both
##   2. no words: the document holds neither key
##   3. words selecting no project: status 6, one CORRECTION: line, no document, no registration
##   4. the facility fails: status 1, its error shown, nothing made
##   5. a tracked item's `mdsc-select-projects` entries, each a selector word the facility resolves: an entry selecting one
##      project continues the start, one selecting none or several refuses, as in case 3
##   6. a value-taking word with no value refuses; 7. every spawn runs in the rig env, the real HOME and tree untouched
## The selection facility is stubbed (AgentsContext, Require, Distro). Offline: env -i children, rig trees only.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
[ -f "$rigHere/rig/AgentsTools.RigItemProjects.decl.include" ] || rigRefuse "AgentsTools.RigItemProjects.decl.include is missing from the package"
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package"
. "$rigTest/check-fixtures/rig-temp.include.sh" || rigRefuse "the rig's temp fixture is missing from the package"
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnProjectsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rigSpawnLeftEnd ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigSkills="$rigTmp/skills"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin" "$rigSkills/keeper-myx" "$rigData/board/running" "$rigData/board/backlog"
cp "$rigTest/check-fixtures/spawn-tracking-place.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: sh-test/check-fixtures/spawn-tracking-place.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIGTEAM1\nSLACK_CHANNEL_EVENT_TRACK=CRIGTRACK1\nSLACK_CHANNEL_EVENT_ALERT=CRIGALERT\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSPAWN_TIER_NORMAL=rig-cli\n' \
	> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"
printf -- '---\nname: keeper-myx\ndescription: rig member\n---\n' > "$rigSkills/keeper-myx/SKILL.md"
printf '# rig armed\n' > "$rigSkills/keeper-myx/keeper-myx.armed.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/keeper-myx/keeper-myx.basic.md"
cat > "$rigWs/DistroAgentsConsole.sh" <<'RIGCONSOLE'
#!/usr/bin/env bash
## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER, records the brief and the HOME it ran under.
cat > "$RIG_SCENARIO/brief"
printf 'rig-cli\n' > "$MDAT_SPAWN_LAUNCH_MARKER"
printf '%s\n' "$HOME" > "$RIG_SCENARIO/console-home"
printf '   📦 PostHandback rig-outcome\n'
RIGCONSOLE
chmod +x "$rigWs/DistroAgentsConsole.sh"
. "$rigTest/check-fixtures/rig-distro-workspace.include.sh" || rigRefuse "the rig's distro workspace fixture is missing from the package"
rigDistroWorkspace "$rigWs" rigns || rigRefuse "the rig's distro workspace could not be built"
rigDistroProject "$rigWs" rigns rig.alpha "Declares: a rig alpha project
"
rigDistroProject "$rigWs" rigns rig.beta "Declares: a rig beta project
"
export MMDAPP="$rigWs"

rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigHeader(){ ## record path, key -- its value, or `-`
	LC_ALL=C awk -v wantField="$2" '
		NR == 1 && $0 != "---" { exit ; }
		$0 == "---" { dashCount++ ; if ( dashCount == 2 ) { exit ; } ; next ; }
		index( $0, wantField ": " ) == 1 { print substr( $0, length( wantField ) + 3 ) ; fieldFound = 1 ; exit ; }
		END { if ( ! fieldFound ) { print "-" ; } ; }
	' "$1"
}
## The stub of the selection facility, sourced into the spawn's bash before the tool runs, so its guarded loads find these
## names and load nothing. A value holding `fail` returns 7; `rig.r*` yields both ids, `rig.a*` and `rig.b*` one each.
cat > "$rigTmp/stub-prelude.include.sh" <<'RIGSTUB'
AgentsToolsDistroDoorSelect(){
	shift
	while [ "$#" -gt 0 ] ; do
		case "$1" in
			--select-projects)
				case "${2:-}" in
					*fail*) return 7 ;;
					rig.r*) printf '%s\n' 'rig/rig.alpha' 'rig/rig.beta' ;;
					rig.a*) printf '%s\n' 'rig/rig.alpha' ;;
					rig.b*) printf '%s\n' 'rig/rig.beta' ;;
				esac
				shift 2
				continue
				;;
		esac
		shift
	done
	return 0
}
RIGSTUB
printf 'export -f AgentsToolsDistroDoorSelect\n' >> "$rigTmp/stub-prelude.include.sh"
. "$rigTmp/stub-prelude.include.sh" || rigRefuse "the stub prelude could not be sourced"
rigBrief="RIG-PROJECTS-TASK-TEXT"
rigSpawn(){ ## extra proxy arguments, the caller member the tool takes first in the call it builds
	rm -f "$rigTmp/brief" "$rigTmp/spawn.out" "$rigTmp/console-home"
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" \
		RIG_STUB_PRELUDE="$rigTmp/stub-prelude.include.sh" \
		bash -c '
			case "$MMDAPP" in "$RIG_SCENARIO"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_SCENARIO"/*) ;; *) exit 99 ;; esac
			. "$RIG_STUB_PRELUDE"
			cd "$MMDAPP" && exec bash "$0" --intern-op-agent-spawn-proxy "$@" --dispatch-doc:create --wait --context rig-projects-check
		' "$rigTool" keeper-myx "$@" <<< "$rigBrief" > "$rigTmp/spawn.out" 2>&1 )
	rigSpawnStatus=$?
	[ -f "$rigTmp/console-home" ] && cat "$rigTmp/console-home" >> "$rigTmp/console-homes"
	local spawnLeft=450
	while [ "$spawnLeft" -gt 0 ] ; do
		[ -n "$( rigSpawnRunning )" ] || break
		sleep 0.2 ; spawnLeft=$(( spawnLeft - 1 ))
	done
	rigOut="$( cat "$rigTmp/spawn.out" )"
}
rigSpawnRunning(){ ## -- the pids of this check's own spawn proxies still running, one a line
	ps -A -ww -o pid=,args= 2> /dev/null | awk -v selfPid="$$" '$1 != selfPid && /DistroAgentsTools.fn.sh --intern-op-agent-spawn-proxy/ && /--context rig-projects-check/ { print $1 ; }'
}
rigSpawnLeftEnd(){
	local leftPids
	leftPids="$( rigSpawnRunning )"
	[ -z "$leftPids" ] || rigProcSignalWithChildren KILL $leftPids
	return 0
}
rigDispatchDoc(){ ## -- its first line `count:<n>`, the count of dispatch documents the board holds in any state; the second line its newest one
	local dispatchCount
	dispatchCount="$( find "$rigData/board" -name 'dispatch-*.md' 2> /dev/null | wc -l | tr -d ' ' )"
	printf 'count:%s\n' "$dispatchCount"
	find "$rigData/board" -name 'dispatch-*.md' 2> /dev/null | sort | tail -1
}
rigProjectsReadBack(){ ## document path -- the ids AgentsToolsRigItemProjectsInto reads, joined, or `status:<rc>`
	local readBackVar readBackOut
	type AgentsToolsRigItemProjectsInto > /dev/null 2>&1 || . "$rigHere/rig/AgentsTools.RigItemProjects.decl.include" || return 1
	AgentsToolsRigItemProjectsInto readBackVar "$1" || { printf 'status:%s\n' "$?" ; return ; }
	readBackOut="$( printf '%s\n' "${readBackVar[@]-}" | sort | paste -sd, - )"
	printf '%s\n' "$readBackOut"
}
## The fixture item: a backlog board item whose project keys the cases vary. `-` writes no key line.
rigSetTracked(){ ## its mdsc-select-projects value, a comma list of entries
	printf -- '---\ntype: task\nfrom: rig\ndate: 2026-12-26 00:00 +0000\nmdsc-select-projects: %s\n---\n\nRIG TRACKED ITEM BODY\n' \
		"$1" > "$rigData/board/backlog/tracked-one.md"
}

echo "-- 1. words selecting two projects reach the dispatch document --"
rigSpawn --select-projects 'rig.r*'
rigDispatch="$( rigDispatchDoc | tail -1 )"
[ -n "$rigDispatch" ] || rigRefuse "the spawn wrote no dispatch document: $( printf '%s\n' "$rigOut" | LC_ALL=C grep -iE 'error|refus|correction' | head -3 )"
rigAssert "it started" "$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" 1
rigAssert "the document carries the selector words" "$( rigHeader "$rigDispatch" mdsc-project-selector )" "--select-projects rig.r*"
rigAssert "the document carries both ids, once each" "$( rigHeader "$rigDispatch" mdsc-select-projects )" "rig/rig.alpha,rig/rig.beta"
rigAssert "the read-back yields both ids" "$( rigProjectsReadBack "$rigDispatch" )" "rig/rig.alpha,rig/rig.beta"

echo "-- 2. no words: the document holds neither key --"
rigSpawn
rigDispatch="$( rigDispatchDoc | tail -1 )"
[ -n "$rigDispatch" ] || rigRefuse "the second spawn wrote no dispatch document"
rigAssert "it started" "$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" 1
rigAssert "no selector line" "$( rigHeader "$rigDispatch" mdsc-project-selector )" "-"
rigAssert "no select-projects line" "$( rigHeader "$rigDispatch" mdsc-select-projects )" "-"
rigAssert "the read-back yields nothing" "$( rigProjectsReadBack "$rigDispatch" )" ""

echo "-- 3. words selecting no project refuse the start --"
rigRegBefore="$( find "$rigWs/.local/agents/sessions" -name projects.selector 2> /dev/null | wc -l | tr -d ' ' )"
rigDocBefore="$( rigDispatchDoc | LC_ALL=C awk 'NR==1' )"
rigSpawn --select-projects rig.none
rigAssert "status 6, one CORRECTION: line" "$rigSpawnStatus:$( printf '%s\n' "$rigOut" | grep -c '^CORRECTION:' || : )" "6:1"
rigAssert "no dispatch document was made" "$( rigDispatchDoc | LC_ALL=C awk 'NR==1' )" "$rigDocBefore"
rigAssert "no session registration was made" "$( find "$rigWs/.local/agents/sessions" -name projects.selector 2> /dev/null | wc -l | tr -d ' ' )" "$rigRegBefore"

echo "-- 4. the facility failing refuses the start --"
rigDocBefore="$( rigDispatchDoc | LC_ALL=C awk 'NR==1' )"
rigSpawn --select-projects rigfail
rigAssert "status 1 and its own error is shown" "$rigSpawnStatus:$( printf '%s\n' "$rigOut" | grep -c '⛔ ERROR' || : )" "1:1"
rigAssert "nothing was made" "$( rigDispatchDoc | LC_ALL=C awk 'NR==1' ):$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" "$rigDocBefore:0"

echo "-- 5. a tracked item's project keys --"
rigSetTracked "rig.a*"
rigSpawn --tracked-item tracked-one.md
rigAssert "an entry selecting one project: the start goes on" "$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" 1
rigSetTracked "rig.none"
rigSpawn --tracked-item tracked-one.md
rigAssert "an entry selecting none refuses, as in case 3" "$rigSpawnStatus:$( printf '%s\n' "$rigOut" | grep -c '^CORRECTION:' || : )" "6:1"
rigSetTracked "rig.r*"
rigSpawn --tracked-item tracked-one.md
rigAssert "an entry selecting several refuses, as in case 3" "$rigSpawnStatus:$( printf '%s\n' "$rigOut" | grep -c '^CORRECTION:' || : )" "6:1"

echo "-- 6. a value-taking word with no value --"
rigSpawn --select-projects
rigAssert "it refuses and starts nothing" "$( printf '%s\n' "$rigOut" | grep -c 'takes a value' || : ):$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" "1:0"

echo "-- 7. the real HOME and the live tree are untouched --"
rigAssert "every console ran under the rig HOME, never the real one" "$( LC_ALL=C awk -v want="$rigTmp" 'NF && $0 != want { bad++ } END { print bad+0 }' "$rigTmp/console-homes" 2> /dev/null )" 0

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SPAWN PROJECTS CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  fix:  the spawn proxy's project scope in sh-lib/spawn/ -- never the assertion" >&2
	exit 1
fi
printf 'SPAWN_PROJECTS: OK (%d assertions, offline, rig tree only)\n' "$rigPass"

