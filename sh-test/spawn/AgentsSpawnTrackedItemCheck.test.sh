#!/usr/bin/env bash
## ^^^ for syntax checking in the editor only
## Behavioural check on a spawn's optional tracked item name, beside any brief source (which item a run works on is a fact about the spawn; which source delivered its brief is another), against the real proxy and the real grant reader in a rig tree.
## Held: a file brief with no tracked name tracks nothing and warns of nothing; with a tracked name it writes `tracks:` and the run reads that item's rows; a name that resolves to no board item refuses and starts nothing; an item source with a different tracked name refuses, the same board item proceeds, and a vault source may not track its own name; a tracked item the member takes no part in grants it no row while its owner reads it; a brief naming a board item tracks none, with one stderr line, and the spawn still starts; the wire's Agent declaration carries the argument; a schedule start (MDAT_SPAWN_START_ITEM) gives its run the item whole after the fixed head of the dispatch (body and Decisions, the Decisions of the epic it names and the plan row of the feature it names, only where it names them; a long item cut at a line with the call that reads on; a second start reads the item as it stands then).
## Offline: a fake console runs no model, a fake curl opens no socket, and every run is an `env -i` child of this rig's own trees.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigTest="${rigHere%/sh-lib}/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigTest/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package"
. "$rigTest/check-fixtures/rig-temp.include.sh" || rigRefuse "the rig's temp fixture is missing from the package"
. "$rigTest/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnTrackedItemCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rigSpawnLeftEnd ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigData="$rigTmp/data"
rigSkills="$rigTmp/skills"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin" "$rigSkills/keeper-myx" "$rigSkills/magic-tester" "$rigWs/WORK"
cp "$rigTest/check-fixtures/spawn-tracking-place.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: sh-test/check-fixtures/spawn-tracking-place.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIGTEAM1\nSLACK_CHANNEL_EVENT_TRACK=CRIGTRACK1\nSLACK_CHANNEL_EVENT_ALERT=CRIGALERT\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\nSPAWN_TIER_NORMAL=rig-cli\n' \
	> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"
for rigMember in keeper-myx magic-tester ; do
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigSkills/$rigMember/SKILL.md"
	printf '# rig armed\n' > "$rigSkills/$rigMember/$rigMember.armed.md"
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/$rigMember/$rigMember.basic.md"
done
## The console the proxy launches records the brief and hands back at once, running no model; it names --cli-configured and MDAT_SPAWN_LAUNCH_MARKER, which the proxy greps for, and its handback keeps the proxy's missing-handback retry timer out of the rig.
cat > "$rigWs/DistroAgentsConsole.sh" <<'RIGCONSOLE'
#!/usr/bin/env bash
## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER and records the brief.
cat > "$RIG_SCENARIO/brief"
printf 'rig-cli\n' > "$MDAT_SPAWN_LAUNCH_MARKER"
printf '%s\n' "$MDAT_SPAWN_SESSION_ID" > "$RIG_SCENARIO/last-spawn"
printf '   📦 PostHandback rig-outcome\n'
RIGCONSOLE
chmod +x "$rigWs/DistroAgentsConsole.sh"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## A board item of this rig, in running: its owner, its `participants:` where it has any, and the row, signed by a holder, that admits a Write of one path.
rigTask(){ ## item name, owner, participants (may be empty), path the row admits
	{
		printf -- '---\ntype: task\nowner: %s\n' "$2"
		[ -z "$3" ] || printf 'participants: %s\n' "$3"
		[ -z "${5:-}" ] || printf '%b\n' "$5"
		printf 'access-control: participants:allow-write:%s:human-owner:20261015T0000Z\n' "$4"
		printf -- '---\n\n# Rig task\n'
	} | rigOwnerBoardPut running "$1.md"
}
## One spawn of this rig, waited for, with a dispatch document so the item it writes is kept; its brief is $rigBrief and its output goes to a file.
rigBrief="RIG-TASK-TEXT"
## The item a schedule start names, and the byte cap a row of this check lowers: both reach the proxy by the environment, as the schedule's own start passes them.
rigStartItem="" rigStartCap=""
rigSpawn(){ ## member, extra proxy arguments...
	local spawnMember="$1"
	shift
	rm -f "$rigTmp/brief" "$rigTmp/last-spawn" "$rigTmp/spawn.out"
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" \
		${rigStartItem:+MDAT_SPAWN_START_ITEM=$rigStartItem} ${rigStartCap:+MDAT_SPAWN_START_ITEM_CAP_BYTES=$rigStartCap} \
		bash -c '
			case "$MMDAPP" in "$RIG_SCENARIO"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_SCENARIO"/*) ;; *) exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$0" --intern-op-agent-spawn-proxy "$@" --dispatch-doc:create --wait --context rig-tracked-item
		' "$rigTool" "$spawnMember" "$@" <<< "$rigBrief" > "$rigTmp/spawn.out" 2>&1 ) || :
	local spawnLeft=450
	while [ "$spawnLeft" -gt 0 ] ; do
		[ -n "$( rigSpawnRunning )" ] || break
		sleep 0.2 ; spawnLeft=$(( spawnLeft - 1 ))
	done
	rigOut="$( cat "$rigTmp/spawn.out" )"
	rigItem="$( printf '%s\n' "$rigOut" | sed -n 's/^DISPATCH_ITEM=//p' | head -1 )"
}
## A spawn's close outlives its call, so it is waited for, bounded: a rig removed under a running close leaves the machine holding its work.
rigSpawnRunning(){ ## -- the pids of this check's own spawn proxies still running, one a line
	ps -A -ww -o pid=,args= 2> /dev/null | awk -v selfPid="$$" '$1 != selfPid && $2 !~ /awk$/ && /DistroAgentsTools.fn.sh --intern-op-agent-spawn-proxy/ && /--context rig-tracked-item/ { print $1 ; }'
}
## Ends what a spawn of this check left behind: its own proxies and no other process.
rigSpawnLeftEnd(){
	local leftPids
	leftPids="$( rigSpawnRunning )"
	[ -z "$leftPids" ] || rigProcSignalWithChildren KILL $leftPids
	return 0
}
## The file of a board item of this rig, in whichever state holds it (a dispatch item's close moves it from running to review), found by its own name.
rigItemPath(){ ## item name
	local itemFound="" itemStateDir
	for itemStateDir in "$rigData"/board/* ; do
		[ -f "$itemStateDir/${1%.md}.md" ] || continue
		itemFound="$itemStateDir/${1%.md}.md"
		break
	done
	printf '%s' "$itemFound"
}
rigHeader(){ ## item path, header -- its value, or `-`
	LC_ALL=C awk -v wantField="$2" '
		NR == 1 && $0 != "---" { exit ; }
		$0 == "---" { dashCount++ ; if ( dashCount == 2 ) { exit ; } ; next ; }
		index( $0, wantField ": " ) == 1 { print substr( $0, length( wantField ) + 3 ) ; fieldFound = 1 ; exit ; }
		END { if ( ! fieldFound ) { print "-" ; } ; }
	' "$1"
}
rigGrantRead(){ ## member, session, tool, path -- what grants it, as the grant read says, or empty
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$rigTool" --intern-op-permission-grant-read "$1" --session-id "$2" --tool "$3" --target "$4" 2> /dev/null ) \
		| sed -n 's/^GRANT: //p' | head -1
}

echo "-- a file brief with no tracked name: the dispatch tracks nothing, and nothing is warned --"
rigSpawn keeper-myx
[ -n "$rigItem" ] || rigRefuse "the first spawn wrote no dispatch item, so nothing below would be measured: $( printf '%s\n' "$rigOut" | LC_ALL=C grep -i 'error' | head -1 )"
rigAssert "it started, and its dispatch tracks nothing" \
	"$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : ):$( rigHeader "$( rigItemPath "$rigItem" )" tracks )" "1:-"
rigAssert "and nothing in its output says it tracks no item" \
	"$( grep -c 'tracks no item' "$rigTmp/spawn.out" 2> /dev/null || : )" 0

echo "-- a file brief with a tracked name: tracks: is written, and the run reads that item's rows --"
rigTask task-20261015T0000Z-rig-alpha keeper-myx "" "$rigWs/WORK/alpha.txt" 'item-products: camunda,ndls\nproducts: rmm2\nstatus: free'
printf 'rig-seed\n' > "$rigWs/WORK/alpha.txt"
rigSpawn keeper-myx --tracked-item task-20261015T0000Z-rig-alpha
rigTracked="$rigItem"
rigAssert "it started, and its dispatch tracks the item it was given" \
	"$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : ):$( rigHeader "$( rigItemPath "$rigTracked" )" tracks )" "1:task-20261015T0000Z-rig-alpha"
rigAssert "the run reads the task's row, as its owner and only participant" \
	"$( rigGrantRead keeper-myx "$( cat "$rigTmp/last-spawn" )" Write "$rigWs/WORK/alpha.txt" )" "planned task-20261015T0000Z-rig-alpha.md"
## The scope of the item is the scope of the session: its record carries the item’s scope lines, and only those.
rigRecord="$( find "$rigWs/.local/agents/spawned" -name "$( cat "$rigTmp/last-spawn" ).spawn.md" 2> /dev/null | head -1 )"
rigAssert "the spawn record carries the scope lines of the item it works on, and none of its other lines" \
	"$( rigHeader "$rigRecord" spawned-by ):$( rigHeader "$rigRecord" item-products ):$( rigHeader "$rigRecord" products ):$( rigHeader "$rigRecord" status )" "task-20261015T0000Z-rig-alpha:camunda,ndls:rmm2:$( rigHeader "$rigRecord" status )"
rigAssert "the record is named in the kept index of the records that carry a scope, once" "$( grep -c -F -x ".local/agents/spawned/${rigRecord#*/.local/agents/spawned/}" "$rigWs/.local/agents/session-scopes.index" 2> /dev/null || : )" "1"
rigAssert "a record of an item with a scope line is not one with the line absent" "$( [ \"$( rigHeader \"$rigRecord\" item-products )\" != - ] && echo present || echo absent )" "present"

echo "-- a tracked name that resolves to no board item: the spawn refuses, and starts nothing --"
rigSpawn keeper-myx --tracked-item task-20261015T0000Z-rig-no-such-item
rigAssert "it refuses, names the item, and starts nothing" \
	"$( printf '%s\n' "$rigOut" | grep -c 'task-20261015T0000Z-rig-no-such-item' || : ):$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" "1:0"

echo "-- an item source and a tracked name: a different one refuses, the same one proceeds --"
rigTask task-20261015T0001Z-rig-beta keeper-myx "" "$rigWs/WORK/beta.txt"
rigSpawn keeper-myx --from-board task-20261015T0000Z-rig-alpha.md --tracked-item task-20261015T0001Z-rig-beta
rigAssert "two items named: it refuses, and starts nothing" \
	"$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" "0"
rigSpawn keeper-myx --from-board task-20261015T0000Z-rig-alpha.md --tracked-item task-20261015T0000Z-rig-alpha
rigAssert "the same item named twice: it proceeds, and tracks it" \
	"$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : ):$( rigHeader "$( rigItemPath "$rigItem" )" tracks )" "1:task-20261015T0000Z-rig-alpha"
## A tracked item is a board item: a vault source cannot track its own name, and `tracks:` is never inferred from the source a brief came from.
rigVaultName="verbatim-20261015T0000Z-rig-vault"
printf '# rig vault brief\n' | rigOwnerVaultPut "$rigVaultName.md" || rigRefuse "the rig's vault item could not be written"
rigSpawn keeper-myx --from-vault "$rigVaultName" --tracked-item "$rigVaultName"
rigAssert "a vault source with its own name tracked: no board item carries it, so it refuses" \
	"$( printf '%s\n' "$rigOut" | grep -c 'names no board item in any state' || : ):$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" "1:0"
rigSpawn keeper-myx --from-vault "$rigVaultName"
rigAssert "a vault source with no tracked name: neither guard refuses it, so it starts" \
	"$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : ):$( printf '%s\n' "$rigOut" | grep -c 'names no board item in any state' || : )" "1:0"

echo "-- a tracked item the member takes no part in: no row is granted by it --"
rigTask task-20261015T0002Z-rig-gamma magic-tester "" "$rigWs/WORK/gamma.txt"
printf 'rig-seed\n' > "$rigWs/WORK/gamma.txt"
rigSpawn keeper-myx --tracked-item task-20261015T0002Z-rig-gamma
rigNotMine="$rigItem"
rigAssert "control: it started, and its dispatch tracks that item" \
	"$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : ):$( rigHeader "$( rigItemPath "$rigNotMine" )" tracks )" "1:task-20261015T0002Z-rig-gamma"
rigAssert "the member is no participant and no owner, so the item grants it no row" \
	"$( rigGrantRead keeper-myx "$( cat "$rigTmp/last-spawn" )" Write "$rigWs/WORK/gamma.txt" )" ""
rigSpawn magic-tester --tracked-item task-20261015T0002Z-rig-gamma
rigAssert "and its owner, spawned on the same item, does read it: one item, two answers" \
	"$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : ):$( rigGrantRead magic-tester "$( cat "$rigTmp/last-spawn" )" Write "$rigWs/WORK/gamma.txt" )" "1:planned task-20261015T0002Z-rig-gamma.md"

echo "-- a brief naming a board item, tracks none: one stderr line, and the spawn still starts --"
rigBrief="Change the loader as task-20261015T0000Z-rig-alpha says, and keep the rest."
rigSpawn keeper-myx
rigAssert "it started, tracks nothing, and says one warning line about it" \
	"$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : ):$( rigHeader "$( rigItemPath "$rigItem" )" tracks ):$( grep -c 'tracks no item' "$rigTmp/spawn.out" 2> /dev/null || : )" "1:-:1"
rigAssert "the warning names the item the brief named" \
	"$( printf '%s\n' "$rigOut" | grep -c 'task-20261015T0000Z-rig-alpha' || : )" 1
## The tooling's own block ahead of the spawner's words lists the open warnings, board items among them: no spawner named those.
rigBrief="$( printf 'SPAWN-PREPARE-BRIEF: keeper-myx\nOpen warnings: task-20261015T0000Z-rig-alpha\nWhen done, hand back and Wait until dismissed.\n\nChange the loader, and keep the rest.' )"
rigSpawn keeper-myx
rigAssert "a board item named only in the tooling's block ahead of the brief is no item the brief names: nothing is warned" \
	"$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : ):$( grep -c 'tracks no item' "$rigTmp/spawn.out" 2> /dev/null || : )" "1:0"
rigBrief="RIG-TASK-TEXT"

echo "-- the wire's Agent declaration carries the argument, so a caller can pass it --"
for rigWire in "$rigHere"/*/AgentsHarnessTools.json ; do break ; done
rigDeclaration="$( awk '/\{"type":"function","function":\{"name":"Agent",/ { print ; exit ; }' "$rigWire" )"
[ -n "$rigDeclaration" ] || rigRefuse "the wire declares no Agent tool, so the served schema was not measured"
rigAssert "the Agent declaration is reached, and its arguments carry tracked_item beside session_id" \
	"$( printf '%s' "$rigDeclaration" | grep -c '"session_id"' ):$( printf '%s' "$rigDeclaration" | grep -c '"tracked_item"' )" "1:1"

echo "-- a schedule start gives its run the item whole, after the fixed head of the dispatch --"
rigStartEpic='epic-blueprint-20261015T0000Z-rig-start'
printf -- '---\ndocument-contract: vault-item.epic-blueprint\ntype: epic-blueprint\nfrom: magic-coordinator\ndate: 2026-11-18 00:00 +0200\n---\n# The rig start epic\n\nSource: `rig.sketch.md`. The rig sprint.\n\nBuilders: keeper-myx.\n\n## Decisions\n\n- RIG-EPIC-DECISION-ONE\n\n---\n\n## S1 - The rig start feature\n\nOwner: keeper-myx. State: open.\n\n1. One outcome a check can pass. Owner: keeper-myx.\n\n## Done\n\n' \
	| rigOwnerVaultPut "$rigStartEpic.md" || rigRefuse "the rig's epic could not be written"
rigStartItemPut(){ ## item name, extra header line (may be empty), token, count of padding lines
	{
		printf -- '---\ntype: task\nowner: keeper-myx\n'
		[ -z "$2" ] || printf '%s\n' "$2"
		printf -- '---\n\n# Rig start item\n\nRIG-BODY-%s. This serves feature S1.\n\n' "$3"
		awk -v padCount="$4" 'BEGIN { for ( padIdx = 1 ; padIdx <= padCount ; padIdx++ ) { printf "rig padding line %d of the item\n", padIdx ; } ; }'
		printf '\n## Decisions\n\n- RIG-ITEM-DECISION-%s\n' "$3"
	} | rigOwnerBoardPut running "$1.md" || rigRefuse "the rig's start item $1 could not be written"
}
rigBriefNorm(){ ## brief text on stdin, the per-run ids and stamps of a start made the same
	LC_ALL=C sed -E -e 's/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/UUID/g' -e 's/[0-9]{8}T[0-9]{4,6}Z/STAMP/g' -e 's/[0-9a-f]{8,}/HEX/g' -e 's/[0-9]{3,}/NUM/g'
}
rigStartA='task-20261015T0010Z-rig-start-a'
rigStartItemPut "$rigStartA" "" ALPHA 0
rigSpawn keeper-myx
rigAssert "control: a start with no start item says nothing of one" "$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : ):$( grep -c -F -- 'The item you start on' "$rigTmp/brief" || : )" "1:0"
rigPlainBrief="$( rigBriefNorm < "$rigTmp/brief" )"
rigStartItem="$rigStartA.md"
rigSpawn keeper-myx
rigAssert "a start item: the dispatch holds the item's body line and its Decisions line" \
	"$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : ):$( grep -c -F -- 'RIG-BODY-ALPHA. This serves feature S1.' "$rigTmp/brief" || : ):$( grep -c -F -- '- RIG-ITEM-DECISION-ALPHA' "$rigTmp/brief" || : )" "1:1:1"
rigAssert "it says in one line that the item is given whole, and names the call that reads it again" \
	"$( grep -c -F -- "The item $rigStartA.md is given here whole, as it stood at your start, its Decisions included: read it again later with DistroAgentsItems.fn.sh --get-board-item $rigStartA.md, never at your first round." "$rigTmp/brief" || : )" 1
rigAssert "the item names no epic: no epic Decisions and no plan row come with it" \
	"$( grep -c -F -- 'Decisions of the epic the item names' "$rigTmp/brief" || : ):$( grep -c -F -- 'plan row of the feature' "$rigTmp/brief" || : ):$( grep -c -F -- 'RIG-EPIC-DECISION-ONE' "$rigTmp/brief" || : )" "0:0:0"
rigAssert "the head of the dispatch is the same bytes as with no start item: the rest of it, the item taken out, reads as the control does" \
	"$( rigBriefNorm < "$rigTmp/brief" | awk '/^## The item you start on, whole/ { skipText = 1 ; } /^## Your sandbox/ { skipText = 0 ; } ! skipText { print ; }' | diff <( printf '%s\n' "$rigPlainBrief" ) - | head -8 )" ""
rigAssert "CONTROL: with the item left in, the two dispatches differ, so the row above sees a difference where there is one" \
	"$( [ "$( rigBriefNorm < "$rigTmp/brief" | diff <( printf '%s\n' "$rigPlainBrief" ) - | grep -c 'RIG-BODY-ALPHA' || : )" -ge 1 ] && echo differs || echo same )" "differs"
rigStartItemPut task-20261015T0011Z-rig-start-b "epic: $rigStartEpic" BETA 0
rigStartItem="task-20261015T0011Z-rig-start-b.md"
rigSpawn keeper-myx
rigAssert "an item that names an epic: the Decisions of that epic come with it, under their own heading" \
	"$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : ):$( grep -c -F -- '## Decisions of the epic the item names' "$rigTmp/brief" || : ):$( grep -c -F -- '### The rig start epic (epic-blueprint-20261015T0000Z-rig-start)' "$rigTmp/brief" || : ):$( grep -c -F -- '- RIG-EPIC-DECISION-ONE' "$rigTmp/brief" || : )" "1:1:1:1"
rigAssert "and the plan row of the feature the item names, where the epic holds it open" \
	"$( grep -c -F -- '- S1 | open | The rig start feature | owner: keeper-myx | open: S1.1' "$rigTmp/brief" || : )" 1
rigStartItemPut "$rigStartA" "" DELTA 0
rigStartItem="$rigStartA.md"
rigSpawn keeper-myx
rigAssert "a second start of the same item, changed since, carries the item as it stands then and nothing of the first" \
	"$( grep -c -F -- 'RIG-BODY-DELTA' "$rigTmp/brief" || : ):$( grep -c -F -- 'RIG-BODY-ALPHA' "$rigTmp/brief" || : )" "1:0"
rigStartItemPut task-20261015T0012Z-rig-start-c "" GAMMA 400
rigStartItem="task-20261015T0012Z-rig-start-c.md"
rigStartCap=2000
rigSpawn keeper-myx
rigCutBlock="$( awk '/^\(the item is cut at line/ { exit ; } blockOn { print ; } /^The item .* is given here whole/ { getline ; blockOn = 1 ; }' "$rigTmp/brief" )"
rigCutLine="$( LC_ALL=C sed -n 's/^(the item is cut at line \([0-9][0-9]*\) of \([0-9][0-9]*\), past the cap of 2000 bytes: read the rest with DistroAgentsItems.fn.sh --get-board-item task-20261015T0012Z-rig-start-c.md --start-line \([0-9][0-9]*\) --end-line \([0-9][0-9]*\))$/\1 \2 \3 \4/p' "$rigTmp/brief" )"
rigCutKept="$( printf '%s\n' "$rigCutBlock" | awk 'END { print NR ; }' )"
rigAssert "an item past the cap is cut at a line: the line it was cut at, of the whole, and the range that reads on" \
	"$rigCutLine" "$rigCutKept $( wc -l < "$( rigItemPath task-20261015T0012Z-rig-start-c )" | LC_ALL=C tr -d ' ' ) $(( rigCutKept + 1 )) $( wc -l < "$( rigItemPath task-20261015T0012Z-rig-start-c )" | LC_ALL=C tr -d ' ' )"
rigAssert "what it keeps is within the cap, and its first line stands where the last one past it does not" \
	"$( [ "$( printf '%s\n' "$rigCutBlock" | wc -c | LC_ALL=C tr -d ' ' )" -le 2000 ] && echo within || echo over ):$( grep -c -F -- 'rig padding line 1 of the item' "$rigTmp/brief" || : ):$( grep -c -F -- 'rig padding line 400 of the item' "$rigTmp/brief" || : )" "within:1:0"
rigStartCap=""
rigStartItem="task-20261015T0013Z-rig-start-none.md"
rigSpawn keeper-myx
rigAssert "a start item that is no board item refuses, names it, and starts nothing" \
	"$( printf '%s\n' "$rigOut" | grep -c 'the start item task-20261015T0013Z-rig-start-none names no board item' || : ):$( printf '%s\n' "$rigOut" | grep -c '^DISPATCH_ITEM=' || : )" "1:0"
rigStartItem=""

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SPAWN TRACKED ITEM CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SPAWN_TRACKED_ITEM: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
