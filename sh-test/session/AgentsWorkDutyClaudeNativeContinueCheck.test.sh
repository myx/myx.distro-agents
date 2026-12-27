#!/usr/bin/env bash
## Behavioural check on S4.6, run rather than read: NOTHING CATCHES A CLAUDE-NATIVE WORK-DUTY THAT ENDS ON ITS
## FINAL ANSWER. The harness's own runs catch this live, inside their one model-call loop
## (AgentsUniversalHarness.sh:1878-1897), and idle-wait there. A claude-native run has no such loop here to
## catch it in: the vendor CLI's own process has already ended by the time the spawn proxy is told. The proxy
## must resume the duty instead, in its own kept session (AgentsToolsSpawnProxyHandbackMissingWorkDutyContinue), the same
## mechanical shape AgentsToolsSpawnProxyHandbackMissingHandbackWarn's own retry already uses.
## Held: a work-duty's own console is called a second time, with MDAT_SPAWN_RESUME=true, after its first call
## gave a handback and exited clean; it is called in the one session the first call ran in; and a round that
## finds the session dismissed stops there, with no third call.
## Offline: the fake curl is the Slack send identity check's; the console is a stand-in that counts its own
## calls and hands back every time.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTest="$MDLT_ORIGIN/myx/myx.distro-agents/sh-test"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"

## A spawn of this rig that is not waited for starts the control thread of its session, a detached process that
## outlives this check: the rig ends it, before its tree is removed (the guard is in AgentsSessionControlStartCheck).
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsWorkDutyClaudeNativeContinueCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" ; rigSkills="$rigTmp/skills" ; rigData="$rigTmp/data"
mkdir -p "$rigWs/.local/.agents" "$rigTmp/bin" "$rigSkills/magic-team" "$rigSkills/keeper-myx" "$rigSkills/magic-coordinator"
rigBoardStates "$rigData" backlog

cp "$rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" \
	|| rigRefuse "the fake curl fixture is missing from the package: $rigTest/check-fixtures/slack-send-identity-check.curl.stub.sh"
chmod +x "$rigTmp/bin/curl"
PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || rigRefuse "the fake curl is not first on PATH, so this check would issue real requests"

## The console the proxy launches: counts its own calls, keeps each call's brief and whether it was a resume,
## hands back and exits clean every time, and marks the session dismissed on the second call -- the loop's
## one way out, so this check runs a bounded number of rounds.
printf '%s\n' '#!/usr/bin/env bash' \
	'## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER and records the context.' \
	'callNo=$(( $( cat "$RIG_SCENARIO/calls" 2> /dev/null || printf 0 ) + 1 ))' \
	'printf "%s" "$callNo" > "$RIG_SCENARIO/calls"' \
	'cat > "$RIG_SCENARIO/brief.$callNo"' \
	'printf "%s\n" "${MDAT_SPAWN_RESUME:-}" > "$RIG_SCENARIO/resume.$callNo"' \
	'printf "%s\n" "$MDAT_SESSION_ID" > "$RIG_SCENARIO/session.$callNo"' \
	'printf "📦 PostHandback\n"' \
	'printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"' \
	'if [ "$callNo" = "1" ] && [ -f "$RIG_SCENARIO/takeover" ] ; then' \
	'	## A later leg of the duty starts under the same session id and writes the one record again: its spawn-id is another.' \
	'	rigRec="$MDAT_SPAWN_SANDBOX_ROOT/$MDAT_SPAWN_SESSION_ID.spawn.md" ; rigTry=0' \
	'	while ! LC_ALL=C grep -q "^supervisor-process: " "$rigRec" 2> /dev/null && [ "$rigTry" -lt 100 ] ; do sleep 0.1 ; rigTry=$(( rigTry + 1 )) ; done' \
	'	LC_ALL=C sed "s/^spawn-id: .*/spawn-id: rig-later-leg/" "$rigRec" > "$rigRec.rig" && mv -f "$rigRec.rig" "$rigRec"' \
	'fi' \
	'if [ "$callNo" = "2" ] ; then' \
	'	mkdir -p "$MMDAPP/.local/agents/sessions/$MDAT_SESSION_ID"' \
	'	: > "$MMDAPP/.local/agents/sessions/$MDAT_SESSION_ID/dismissed"' \
	'fi' > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"

printf '# rig armed\n' > "$rigSkills/keeper-myx/keeper-myx.armed.md"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigSkills/magic-coordinator/magic-coordinator.basic.md"
printf '# rig armed\n' > "$rigSkills/magic-coordinator/magic-coordinator.armed.md"
printf -- '---\nexecutors: keeper-myx\nmaintainers: keeper-myx\nrequires-session-kind: standalone\n---\n# rig work-duty routine fixture\n' \
	> "$rigSkills/keeper-myx/keeper-myx.work-duty.routine.md"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' >> "$rigWs/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env"

rigPasses=0 rigFails=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}

echo "-- a work-duty that hands back and ends clean is resumed, not closed --"
env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_TOOL="$rigTool" \
	bash -c 'cd "$MMDAPP" && exec bash "$RIG_TOOL" --spawn-session --routine keeper-myx.work-duty.routine.md keeper-myx' \
	> "$rigTmp/run.out" 2>&1 < /dev/null

rigWaited=0
while [ ! -f "$rigTmp/resume.2" ] && [ "$rigWaited" -lt 60 ] ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done

rigAssert "the console was called at least twice: the plain end did not stop it" "$( [ -f "$rigTmp/resume.2" ] && echo yes || echo no )" "yes"
rigAssert "the second call is a resume" "$( cat "$rigTmp/resume.2" 2> /dev/null )" "true"
rigAssert "the second call ran in the same session as the first" \
	"$( [ -s "$rigTmp/session.1" ] && [ "$( cat "$rigTmp/session.1" 2> /dev/null )" = "$( cat "$rigTmp/session.2" 2> /dev/null )" ] && echo same || echo "differ" )" "same"

## The second call marked the session dismissed: the loop's one way out. Give it a moment, then
## confirm no third call ever came.
sleep 2
rigAssert "a dismissed session is not resumed a third time" "$( [ -f "$rigTmp/resume.3" ] && echo yes || echo no )" "no"

echo "-- a leg whose record a later leg of the duty wrote is neither resumed nor closed by the earlier leg's shell --"
## Its own session: a start of a duty routine joins the session the schedule kept for its member, and that session was dismissed above.
rm -f "$rigTmp/calls" "$rigTmp"/brief.* "$rigTmp"/resume.* "$rigTmp"/session.* "$rigWs/.local/agents/schedule/duty-session/keeper-myx" ; : > "$rigTmp/takeover"
env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" \
	MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigTmp" RIG_TOOL="$rigTool" \
	bash -c 'cd "$MMDAPP" && exec bash "$RIG_TOOL" --spawn-session --routine keeper-myx.work-duty.routine.md keeper-myx' \
	> "$rigTmp/run2.out" 2>&1 < /dev/null
rigSessionTwo="$( awk -F= '$1 == "SESSION_ID" { print $2 ; exit ; }' "$rigTmp/run2.out" )"
rigRecordTwo="$( ls "$rigWs/.local/agents/spawned"/*/"$rigSessionTwo.spawn.md" 2> /dev/null | head -n 1 )"
rigWaited=0
while [ ! -f "$rigTmp/session.1" ] && [ "$rigWaited" -lt 60 ] ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
## The earlier leg's shell is the supervisor its record names; it has ended when that process has.
rigSuper="" rigWaited=0
while [ -z "$rigSuper" ] && [ "$rigWaited" -lt 30 ] ; do
	rigSuper="$( LC_ALL=C awk '$0 == "---" { if ( ++fenceCount > 1 ) exit ; next ; } fenceCount == 1 && index( $0, "supervisor-process: " ) == 1 { split( substr( $0, 21 ), wordList, " " ) ; print wordList[1] ; exit ; }' "$rigRecordTwo" 2> /dev/null )"
	[ -n "$rigSuper" ] || { sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; }
done
rigWaited=0
while [ -n "$rigSuper" ] && kill -0 "$rigSuper" 2> /dev/null && [ "$rigWaited" -lt 90 ] ; do sleep 1 ; rigWaited=$(( rigWaited + 1 )) ; done
rigAssert "the earlier leg's shell ended" "$( [ -n "$rigSuper" ] && ! kill -0 "$rigSuper" 2> /dev/null && echo yes || echo no )" "yes"
rigAssert "the console was called once: the earlier leg's shell resumed nothing" "$( cat "$rigTmp/calls" 2> /dev/null )" "1"
rigAssert "the record of the later leg still says it runs" "$( LC_ALL=C awk '$0 == "---" { if ( ++fenceCount > 1 ) exit ; next ; } fenceCount == 1 && index( $0, "status: " ) == 1 { print substr( $0, 9 ) ; exit ; }' "$rigRecordTwo" 2> /dev/null )" "spawn-started"
[ "$rigFails" -eq 0 ] || { echo "  what the second start said:" ; tail -n 12 "$rigTmp/run2.out" | cut -c1-200 ; }

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ WORK DUTY CLAUDE-NATIVE CONTINUE CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
echo "WORK_DUTY_CLAUDE_NATIVE_CONTINUE: OK ($rigPasses assertions, offline)"
