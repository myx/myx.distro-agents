#!/usr/bin/env bash
## Behavioural check on the spawn proxy's session scope arguments: --session-products <ids> and the bare project selector words, given
## beside a file brief, reach the spawn record as `item-products:` and `mdsc-project-selector:` lines, the selector words reach the
## session's registration as one line, and the record joins the kept scope index. A start with none of them writes neither line and no
## index row. Held:
##   1. --session-products camunda,ndls: the record carries `item-products: camunda,ndls`, and is named in the index
##   2. selector words `--select-projects myx.proj --filter-projects 'util.'`: the record carries `mdsc-project-selector:` with the
##      words, and the session's `projects.selector` holds them as one line
##   3. a bad product id is refused and starts nothing; a value-taking selector word with no value is refused and starts nothing
## Offline: a fake console runs no model, a fake curl opens no socket, and every run is an `env -i` child of this rig's own trees.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package"
. "$rigTest/check-fixtures/rig-temp.include.sh" || rigRefuse "the rig's temp fixture is missing from the package"
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnSessionScopeCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rigSpawnLeftEnd ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigSkills="$rigTmp/skills"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin" "$rigSkills/keeper-myx" "$rigData/board/running"
cp "$rigTest/check-fixtures/spawn-tracking-place.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: sh-test/check-fixtures/spawn-tracking-place.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIGTEAM1\nSLACK_CHANNEL_EVENT_TRACK=CRIGTRACK1\nSLACK_CHANNEL_EVENT_ALERT=CRIGALERT\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' \
	> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"
printf -- '---\nname: keeper-myx\ndescription: rig member\n---\n' > "$rigSkills/keeper-myx/SKILL.md"
printf '# rig armed\n' > "$rigSkills/keeper-myx/keeper-myx.armed.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/keeper-myx/keeper-myx.basic.md"
cat > "$rigWs/DistroAgentsConsole.sh" <<'RIGCONSOLE'
#!/usr/bin/env bash
## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER and records the brief.
cat > "$RIG_SCENARIO/brief"
printf 'rig-cli\n' > "$MDAT_SPAWN_LAUNCH_MARKER"
printf '%s\n' "$MDAT_SPAWN_SESSION_ID" > "$RIG_SCENARIO/last-spawn"
printf '   📦 PostHandback rig-outcome\n'
RIGCONSOLE
chmod +x "$rigWs/DistroAgentsConsole.sh"
## the start resolves its selector words, so the rig holds one project they select
. "$rigTest/check-fixtures/rig-distro-workspace.include.sh" || rigRefuse "the rig's distro workspace fixture is missing from the package"
rigDistroWorkspace "$rigWs" util.repository-rig || rigRefuse "the rig's distro workspace could not be built"
rigDistroProject "$rigWs" util.repository-rig myx.proj "Declares: a rig project
"

rigPass=0 rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigBrief="RIG-SCOPE-TASK-TEXT"
rigSpawn(){ ## member, extra proxy arguments...
	local spawnMember="$1"
	shift
	rm -f "$rigTmp/brief" "$rigTmp/last-spawn" "$rigTmp/spawn.out"
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" \
		bash -c '
			case "$MMDAPP" in "$RIG_SCENARIO"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_SCENARIO"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$0" --intern-op-agent-spawn-proxy "$@" --dispatch-doc:create --wait --context rig-session-scope
		' "$rigTool" "$spawnMember" "$@" <<< "$rigBrief" > "$rigTmp/spawn.out" 2>&1 ) || :
	local spawnLeft=450
	while [ "$spawnLeft" -gt 0 ] ; do
		[ -n "$( rigSpawnRunning )" ] || break
		sleep 0.2 ; spawnLeft=$(( spawnLeft - 1 ))
	done
	rigOut="$( cat "$rigTmp/spawn.out" )"
}
rigSpawnRunning(){ ## -- the pids of this check's own spawn proxies still running, one a line
	ps -A -ww -o pid=,args= 2> /dev/null | awk -v selfPid="$$" '$1 != selfPid && $2 !~ /awk$/ && /DistroAgentsTools.fn.sh --intern-op-agent-spawn-proxy/ && /--context rig-session-scope/ { print $1 ; }'
}
rigSpawnLeftEnd(){
	local leftPids
	leftPids="$( rigSpawnRunning )"
	[ -z "$leftPids" ] || rigProcSignalWithChildren KILL $leftPids
	return 0
}
rigHeader(){ ## record path, key -- its value, or `-`
	LC_ALL=C awk -v wantField="$2" '
		NR == 1 && $0 != "---" { exit ; }
		$0 == "---" { dashCount++ ; if ( dashCount == 2 ) { exit ; } ; next ; }
		index( $0, wantField ": " ) == 1 { print substr( $0, length( wantField ) + 3 ) ; fieldFound = 1 ; exit ; }
		END { if ( ! fieldFound ) { print "-" ; } ; }
	' "$1"
}

echo "-- 1. --session-products reaches the record and the index --"
rigSpawn keeper-myx --session-products camunda,ndls
rigRecord="$( find "$rigWs/.local/agents/spawned" -name "$( cat "$rigTmp/last-spawn" ).spawn.md" 2> /dev/null | head -1 )"
[ -n "$rigRecord" ] || rigRefuse "the spawn wrote no record: $( printf '%s\n' "$rigOut" | LC_ALL=C grep -iE 'error|refus' | head -3 )"
rigAssert "it started" "$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" 1
rigAssert "the record carries the products line" "$( rigHeader "$rigRecord" item-products )" "camunda,ndls"
rigAssert "the record is named in the kept index" "$( grep -c -F -x ".local/agents/spawned/${rigRecord#*/.local/agents/spawned/}" "$rigWs/.local/agents/session-scopes.index" 2> /dev/null || printf 0 )" 1

echo "-- 2. selector words reach the record and the registration --"
rigSpawn keeper-myx --select-projects myx.proj --filter-projects 'util.'
rigRecord="$( find "$rigWs/.local/agents/spawned" -name "$( cat "$rigTmp/last-spawn" ).spawn.md" 2> /dev/null | head -1 )"
[ -n "$rigRecord" ] || rigRefuse "the second spawn wrote no record"
rigSpawnSession="$( cat "$rigTmp/last-spawn" )"
rigAssert "it started" "$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" 1
rigAssert "the record carries the selector scope line" "$( rigHeader "$rigRecord" mdsc-project-selector )" "--select-projects myx.proj --filter-projects util."
rigAssert "the registration holds the words as one line" "$( cat "$rigWs/.local/agents/sessions/$rigSpawnSession/projects.selector" 2> /dev/null || printf none )" "--select-projects myx.proj --filter-projects util."
rigAssert "the record is named in the kept index" "$( grep -c -F -x ".local/agents/spawned/${rigRecord#*/.local/agents/spawned/}" "$rigWs/.local/agents/session-scopes.index" 2> /dev/null || printf 0 )" 1

echo "-- 3. refused values start nothing --"
rigSpawn keeper-myx --session-products 'Bad Id'
rigAssert "a bad product id refuses" "$( grep -c -F 'comma list of product ids' "$rigTmp/spawn.out" || : ):$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" "1:0"
rigSpawn keeper-myx --select-projects
rigAssert "a value-taking selector word with no value refuses" "$( grep -c -F 'takes a value' "$rigTmp/spawn.out" || : ):$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" "1:0"
rigSpawn keeper-myx --select-projects $'a\nb'
rigAssert "a selector value with a newline refuses" "$( grep -c -F 'takes a value' "$rigTmp/spawn.out" || : ):$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" "1:0"
rigSpawn keeper-myx --select-projects $'a\rb'
rigAssert "a selector value with a carriage return refuses" "$( grep -c -F 'takes a value' "$rigTmp/spawn.out" || : ):$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" "1:0"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ SPAWN SESSION SCOPE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  fix:  the spawn proxy's session scope arms in sh-lib/spawn/ -- never the assertion" >&2
	exit 1
fi
printf 'SPAWN_SESSION_SCOPE: OK (%d assertions, offline, rig tree only)\n' "$rigPass"
