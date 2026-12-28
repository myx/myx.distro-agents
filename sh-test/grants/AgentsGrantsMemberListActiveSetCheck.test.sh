#!/usr/bin/env bash
## Behavioural check on the no-session permission list (AgentsToolsGrantsMemberList): it builds the granted stores and the member's run rows from the active set's live blocks alone. A 23,524-row historical registry fixture is neither read nor rebuilt, and AgentsToolsSessionStoreSessionFoldersFind is not called.
## Held: the active session's own grant keeps its expiry, the active run's grant keeps its runs expiry, the historical grant disappears.
## Offline: a fake curl first on PATH logs each Slack call and opens no socket; the workspace, registry and stores are this rig's own temp tree.
## Guards: sh-lib/grants/AgentsTools.Grants.decl.include sh-lib/grants/AgentsGrantsMemberRuns.awk sh-lib/grants/AgentsGrantsActiveStores.awk
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigFn="$rigPackage/sh-scripts/DistroAgentsGrants.fn.sh"
rigToolsFn="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigFn" ] || rigRefuse "the grants tool is not at: $rigFn"
[ -f "$rigToolsFn" ] || rigRefuse "the tools dispatcher is not at: $rigToolsFn"
[ -f "$rigPackage/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh" ] || rigRefuse "the fake curl fixture is missing"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsGrantsMemberListActiveSetCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap '[ -n "${RIG_KEEP:-}" ] || { chmod -R u+w "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp" ; }' EXIT
rigWs="$rigTmp/ws" rigData="$rigTmp/data" rigHome="$rigTmp/home" rigSkills="$rigTmp/skills" rigScenario="$rigTmp/scenario"
mkdir -p "$rigWs/.local/.agents" "$rigWs/.local/agents/spawned" "$rigWs/.local/agents/sessions" "$rigWs/.local/agents/live" \
	"$rigWs/.local/temp" "$rigHome" "$rigSkills" "$rigTmp/bin" "$rigScenario" || exit 1
cp "$rigPackage/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" && chmod +x "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl could not be installed"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_HUMAN_OWNER=URIGOWNER\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
for rigMember in magic-coordinator keeper-myx ; do
	mkdir -p "$rigWs/.local/agents/members/$rigMember"
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigWs/.local/agents/members/$rigMember/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.basic.md"
done
printf 'magic-coordinator:ws:workspace:Edit(/%s/COORD/**)\n' "$rigWs" > "$rigWs/.local/agents/permissions.registry"
rigOwnerWs="$rigWs" rigOwnerData="$rigData" rigOwnerHome="$rigHome" rigOwnerSkills="$rigSkills"
rigHost="$( hostname -s 2> /dev/null )" || rigHost="unknown"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigRunEnv=()
rigRun(){ ## result file, command...
	local runOut="$1" ; shift
	: > "$rigScenario/calls" ; : > "$rigScenario/bodies"
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		RIG_TMP="$rigTmp" RIG_SCENARIO="$rigScenario" ${rigRunEnv[@]+"${rigRunEnv[@]}"} \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			[ "$( command -v curl )" = "$RIG_TMP/bin/curl" ] || exit 98
			cd "$MMDAPP" && exec "$@"
		' rig "$@" > "$runOut" 2>&1
	printf '%s' "$?" > "$runOut.rc"
}
rigOp(){ ## result file, operation and arguments...
	local opOut="$1" ; shift
	rigRun "$opOut" bash "$rigFn" "$@"
}
rigInternOp(){ ## result file, internal operation and arguments...
	local opOut="$1" ; shift
	rigRun "$opOut" bash "$rigToolsFn" "$@"
}
rigRefusalOf(){ ## result file -- the refusal id it printed
	LC_ALL=C sed -n 's/^\(refusal-[0-9a-f-]*\)$/\1/p' "$1" | sed -n 1p
}

echo "-- the active grant holders: one session store, one run store, and a historical store --"
rigItemStem="task-20261227T1200Z-grants-active-set"
rigS="rig-active-session"
rigR="rig-active-run"
rigH="rig-historical-holder"
rigBoardStates "$rigData" running || rigRefuse "the board's running state could not be made ready"
printf -- '---\ntype: task\nowner: magic-coordinator\nstatus: task\n---\n\n# Rig active grant item\n' \
	| rigStoreItem "$rigData" board running "$rigItemStem.md" || rigRefuse "the active grant's board item could not be written"
printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\ntracking-name: %s\nhost: %s\nowner: magic-coordinator\nstatus: spawn-succeeded\nexit-code: 0\nstarted-at: 2026-12-01 09:00 +0200\nresolved-at: 2026-12-01 09:30 +0200\nspawns: %s\n---\n\n# Spawn session: %s\n' \
	"$rigS" "$rigR" "$rigR" "$rigHost" "$rigItemStem" "$rigR" \
	| rigOwnerSpawnPut "$rigR" || rigRefuse "the active run's record could not be written"

## One refusal and one grant for each holder: the active session, the active run's own store, and the historical holder.
rigRefusalAndGrant(){ ## session id, target path -- sets grantRef
	local roleSession="$1" roleTarget="$2" roleId
	rigInternOp "$rigTmp/refuse.$roleSession.out" --intern-op-permission-refusal-log magic-coordinator --session-id "$roleSession" \
		--tool Write --target "$roleTarget" --reason "rig active-set grant"
	roleId="$( rigRefusalOf "$rigTmp/refuse.$roleSession.out" )"
	[ -n "$roleId" ] || rigRefuse "no refusal was recorded for $roleSession (rc $( < "$rigTmp/refuse.$roleSession.out.rc" )): $( cat "$rigTmp/refuse.$roleSession.out" )"
	rigInternOp "$rigTmp/grant.$roleSession.out" --intern-op-permission-grant-open human-owner --session-id "$roleSession" \
		--refusal-id "$roleId" --kind session
	[ "$( < "$rigTmp/grant.$roleSession.out.rc" )" = 0 ] || rigRefuse "the grant for $roleSession was not written: $( cat "$rigTmp/grant.$roleSession.out" )"
	grantRef="$roleId"
}
grantRef=""
rigRefusalAndGrant "$rigS" "$rigWs/ACTIVE-session-grant.txt" ; rigRefS="$grantRef"
rigRefusalAndGrant "$rigR" "$rigWs/ACTIVE-run-grant.txt" ; rigRefR="$grantRef"
rigRefusalAndGrant "$rigH" "$rigWs/HISTORICAL-grant.txt" ; rigRefH="$grantRef"
[ -s "$rigWs/.local/agents/sessions/$rigS/grants" ] && [ -s "$rigWs/.local/agents/sessions/$rigR/grants" ] \
	&& [ -s "$rigWs/.local/agents/sessions/$rigH/grants" ] || rigRefuse "the grant stores were not written"

## The active session's live block, by the store's own writer: its D row and the S row of its one record.
type AgentsToolsSessionStores > /dev/null 2>&1 || . "$rigPackage/sh-lib/session/AgentsTools.SessionStores.decl.include" || exit 1
rigOwnerStore AgentsToolsSessionLiveBlockStartWrite "$rigS" "$rigR" "$rigR" > /dev/null \
	|| rigRefuse "the active session's live block could not be written"
[ -s "$rigWs/.local/agents/live/$rigS.rows" ] || rigRefuse "the active session's live block is missing"
[ ! -e "$rigWs/.local/agents/live/$rigH.rows" ] || rigRefuse "the historical holder must stay outside the active set"

## The 23,524-row registry: a row for the active run, a row for the historical holder, and 23,522 settled old rows.
## The active row's owner is the member, so the old run scan has a run to report from it.
rigRegistry="$rigWs/.local/agents/spawned-sessions.registry"
LC_ALL=C awk -v activeRun="$rigR" -v activeSession="$rigS" -v historicalId="$rigH" -v hostName="$rigHost" -v totalRows=23524 '
BEGIN {
	printf "%s %s - %s magic-coordinator spawn-succeeded 0 %s - - ws-rig 2026-12-01_09:00_+0200 2026-12-01_09:30_+0200 - - - - -\n", activeRun, activeSession, hostName, activeRun
	printf "%s %s - %s keeper-myx spawn-succeeded 0 %s - - ws-rig 2026-01-01_09:00_+0000 2026-01-01_09:30_+0000 - - - - -\n", historicalId, historicalId, hostName, historicalId
	for ( oldAt = 3 ; oldAt <= totalRows ; oldAt++ ) {
		printf "oldrun%05d oldrun%05d - %s plain-agent spawn-succeeded 0 oldrun%05d - - ws-rig 2026-01-01_00:00_+0000 2026-01-01_00:01_+0000 - - - - -\n", oldAt, oldAt, hostName, oldAt
	}
}' > "$rigRegistry" || rigRefuse "the historical registry fixture could not be written"
[ "$( LC_ALL=C awk 'END { print NR ; }' "$rigRegistry" )" = 23524 ] || rigRefuse "the historical registry fixture is not 23524 rows"
rigRegistrySum="$( cksum "$rigRegistry" )"

echo "-- the call trace: a DEBUG trap sees the calls the old path made --"
cat > "$rigTmp/trace.sh" <<'RIG_TRACE'
set -T
trap 'case "$BASH_COMMAND" in *AgentsToolsSessionStoreSessionFoldersFind*|*spawned-sessions.registry*) printf "%s\n" "$BASH_COMMAND" >> "$DBGLOG" ;; esac' DEBUG
RIG_TRACE
## The same trap, in one small call of the shape the old path used: a function call and a registry read are seen.
mkdir -p "$rigTmp/control-ws/.local/agents/sessions/rig-control" "$rigTmp/control-ws/.local/agents"
printf 'rig-control rig-control - host plain-agent spawn-succeeded 0 rig-control - - ws-rig 2026-01-01_00:00_+0000 2026-01-01_00:01_+0000 - - - - -\n' > "$rigTmp/control-ws/.local/agents/spawned-sessions.registry"
: > "$rigTmp/control-ws/.local/agents/sessions/rig-control/grants"
: > "$rigTmp/control.log"
env -i PATH="/usr/bin:/bin:/usr/sbin:/sbin" HOME="$rigTmp/home" MMDAPP="$rigTmp/control-ws" MDLT_ORIGIN="$MDLT_ORIGIN" \
	BASH_ENV="$rigTmp/trace.sh" DBGLOG="$rigTmp/control.log" bash -c '
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionStoreSessionFoldersFind.decl.include" || exit 1
		AgentsToolsSessionStoreSessionFoldersFind "$MMDAPP" grants > /dev/null
		LC_ALL=C awk "END { print NR + 0 }" "$MMDAPP/.local/agents/spawned-sessions.registry" > /dev/null
	' || rigRefuse "the control call for the trace instrument failed"
rigAssert "control: the trace sees a SessionFoldersFind call" \
	"$( [ "$( LC_ALL=C grep -c 'AgentsToolsSessionStoreSessionFoldersFind' "$rigTmp/control.log" 2> /dev/null )" -gt 0 ] && echo seen || echo none )" seen
rigAssert "control: the trace sees a registry read" \
	"$( [ "$( LC_ALL=C grep -c 'spawned-sessions.registry' "$rigTmp/control.log" 2> /dev/null )" -gt 0 ] && echo seen || echo none )" seen

echo "-- the no-session list reads the active set, not the historical registry --"
: > "$rigTmp/trace.log"
rigRunEnv=( MDAT_SPAWN_AGENT=magic-coordinator MDAT_SESSION_ID="$rigS" BASH_ENV="$rigTmp/trace.sh" DBGLOG="$rigTmp/trace.log" )
rigOp "$rigTmp/list.out" --list-permissions --member magic-coordinator
rigRunEnv=()
rigAssert "the list command ran and exited zero" "$( < "$rigTmp/list.out.rc" )" 0
rigAssert "it calls no AgentsToolsSessionStoreSessionFoldersFind" \
	"$( LC_ALL=C grep -c 'AgentsToolsSessionStoreSessionFoldersFind' "$rigTmp/trace.log" 2> /dev/null || : )" 0
rigAssert "it reads no spawned-sessions.registry row" \
	"$( LC_ALL=C grep -c 'spawned-sessions.registry' "$rigTmp/trace.log" 2> /dev/null || : )" 0
rigAssert "it leaves the historical registry fixture untouched" "$( cksum "$rigRegistry" )" "$rigRegistrySum"

echo "-- the active grants keep the rows and expiry they had --"
rigListRef(){ ## ref -- the one list line whose origin names the ref
	awk -F'\t' -v refWant="$1" 'index( $5, refWant " by " ) == 1 { print }' "$rigTmp/list.out"
}
rigAssert "the active session grant's whole row is unchanged, ending with its session" \
	"$( rigListRef "$rigRefS" )" \
	"$( printf 'session\tWrite\t%s\t-\t%s by human-owner\tuntil session %s ends' "$rigWs/ACTIVE-session-grant.txt" "$rigRefS" "$rigS" )"
rigAssert "the active run grant's whole row is unchanged, ending with its open item and running session" \
	"$( rigListRef "$rigRefR" )" \
	"$( printf 'session\tWrite\t%s\t-\t%s by human-owner\twhile item %s is open and session %s runs' "$rigWs/ACTIVE-run-grant.txt" "$rigRefR" "$rigItemStem" "$rigS" )"
rigAssert "the historical session grant is not listed" "$( rigListRef "$rigRefH" | awk 'END { print NR + 0 ; }' )" 0
rigAssert "the list names exactly the two active grants of this fixture" \
	"$( awk -F'\t' -v refOne="$rigRefS" -v refTwo="$rigRefR" 'index( $5, refOne " by " ) == 1 || index( $5, refTwo " by " ) == 1 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/list.out" )" 2

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ GRANTS MEMBER LIST ACTIVE SET CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'GRANTS_MEMBER_LIST_ACTIVE_SET: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
