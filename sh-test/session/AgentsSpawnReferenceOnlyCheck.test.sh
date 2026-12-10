#!/usr/bin/env bash
## Check on the rule that nothing runs as an identity record, run against a rig machine built here: a member whose SKILL.md says `status: reference-only` (human-owner is one) is the record of a person, no acting member, and no start starts it.
## Held on each way a member is started: the spawn proxy (--intern-op-agent-spawn-proxy) in every form of its call, --spawn-session (a member named, or a routine whose executors name it) and the harness tool Agent; --manager-spawn-member refuses in the same line and --manager-routine-list says not-startable. Each is refused in one plain line that names the member, and a refused start leaves nothing behind.
## The refusal is by the status line, not by a name: the same member with `status: active`, one with no SKILL.md and a caller that is no member start; magic-team is refused by a rule of its own. One function says what a reference-only member is and one refuses a start, and the spawn proxy and both operations ask it first.
## A stand-in console records each start and a fake curl answers Slack. No real CLI is started. Offline; only the rig's own tree is read or written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
for rigHarness in "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsUniversalHarness.sh ; do break ; done
rigProxy="--intern-op-agent-spawn-proxy"

[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: the tool is not at the origin this workspace resolves: $MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh -- refusing to report a result" >&2 ; exit 1 ; }
[ -f "$rigHarness" ] || { echo "⛔ ERROR: the harness is not in the package: $MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/*/AgentsUniversalHarness.sh -- refusing to report a result" >&2 ; exit 1 ; }
## A spawn of this rig that is not waited for starts a detached control thread of its session: the rig ends it before its tree is removed.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || { echo "⛔ ERROR: the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSpawnReferenceOnlyCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwX -- "$rigTmp" 2> /dev/null ; rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp" 2> /dev/null || { sleep 3 ; rm -rf -- "$rigTmp" 2> /dev/null ; }' EXIT
rigWs="$rigTmp/ws-here" ; rigThere="$rigTmp/ws-there" ; rigHome="$rigTmp/home" ; rigData="$rigTmp/data" ; rigScenarioDir="$rigTmp/sc"
rigSkills="$rigWs/.local/agents/members"
rigThereSkills="$rigThere/.local/agents/members"
mkdir -p "$rigTmp/bin" "$rigScenarioDir" "$rigWs/.local/.agents" "$rigSkills" "$rigThere/.local/.agents" "$rigThereSkills" "$rigHome/.agents/magic-team"
rigBoardStates "$rigData" running
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" \
	|| { echo "⛔ ERROR: the fake curl fixture is missing from the package: $MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh -- refusing to report a result" >&2 ; exit 1 ; }
chmod +x "$rigTmp/bin/curl"
export PATH="$rigTmp/bin:$PATH"
[ "$( command -v curl )" = "$rigTmp/bin/curl" ] || { echo "⛔ ERROR: the fake curl is not first on PATH, so this check would issue real requests -- refusing to report a result" >&2 ; exit 1 ; }

rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigWaitFor(){ ## seconds, test command...
	local waitLeft="$1"
	while ! "${@:2}" && [ "$waitLeft" -gt 0 ] ; do sleep 1 ; waitLeft=$(( waitLeft - 1 )) ; done
	"${@:2}"
}

## The rig machine: ws-here is the workspace every call is made from; ws-there holds a member ws-here does not.
rigMember(){ ## member set root, member, status ("" for no SKILL.md) -- a member's folder with the files a start of it reads
	mkdir -p "$1/$2"
	printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$1/$2/$2.basic.md"
	printf '# rig armed\n' > "$1/$2/$2.armed.md"
	[ -z "$3" ] || printf -- '---\nname: %s\nstatus: %s\ninvocation_mode: auto\n---\n\n# %s\n' "$2" "$3" "$2" > "$1/$2/SKILL.md"
}
rigRoutine(){ ## member set root, owner, short name, executors
	printf -- '---\nexecutors: %s\nmaintainers: magic-coordinator\nrequires-session-kind: standalone\n---\n# %s.%s.routine — the actual procedure\n' "$4" "$2" "$3" > "$1/$2/$2.$3.routine.md"
}
for rigRoot in "$rigSkills" "$rigThereSkills" ; do
	rigMember "$rigRoot" magic-team active
	printf -- '---\nexecutors: magic-coordinator\nmaintainers: magic-coordinator\ninvitees: magic-team\nrequires-session-kind: coworking\n---\n# rig coworking routine fixture\n' > "$rigRoot/magic-team/magic-team.coworking.routine.md"
done
rigMember "$rigSkills" keeper-myx active
rigMember "$rigSkills" keeper-plain ""
rigMember "$rigSkills" magic-coordinator active
rigMember "$rigSkills" human-owner reference-only
rigMember "$rigSkills" keeper-ref reference-only
rigMember "$rigThereSkills" keeper-thereref reference-only
rigRoutine "$rigSkills" keeper-myx solo keeper-myx
rigRoutine "$rigSkills" keeper-myx owner human-owner
rigRoutine "$rigSkills" keeper-myx both 'keeper-myx, human-owner'
{
	printf '%s\t%s\tsource-symlink\t%s\t%s\n' keeper-myx "$rigWs" myx/pkg/skillset/keeper-myx "$rigSkills/keeper-myx"
	printf '%s\t%s\tsource-symlink\t%s\t%s\n' keeper-thereref "$rigThere" myx/pkg/skillset/keeper-thereref "$rigThereSkills/keeper-thereref"
} > "$rigHome/.agents/magic-team/members.registry"
printf 'ws-here\t%s\nws-there\t%s\n' "$rigWs" "$rigThere" > "$rigHome/.agents/magic-team/directories.registry"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_BOT_TOKEN=rig-bot-token-TEAM\n' > "$rigWs/.local/.agents/magic-team.agent.env"
## The console a start runs: it keeps the brief it was given under the member it was started as, and hands back.
printf '%s\n' '#!/usr/bin/env bash' \
	'## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER and records who was started, with what.' \
	'cat > "$RIG_SCENARIO/brief.$MDAT_SPAWN_AGENT.$MDAT_SPAWN_SESSION_ID"' \
	'printf "📦 SubagentHandback\n"' \
	'printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"' > "$rigWs/DistroAgentsConsole.sh"
chmod +x "$rigWs/DistroAgentsConsole.sh"

rigRun(){ ## tool arguments... -- one dispatcher call from the rig workspace, a brief on standard input; its status is returned, stdout is in out, stderr in err
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigScenarioDir" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" <<< "RIG-BRIEF-TEXT"
}
rigAgent(){ ## tool argument JSON -- the harness tool Agent, served: what it answers in out, what it traces of the call in err; its status is returned
	printf '%s' "$1" | ( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" PATH="$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		HARNESS_PROVIDER_NAME=rig HARNESS_SELF_NAME=rig RIG_SCENARIO="$rigScenarioDir" bash "$rigHarness" --intern-tool Agent --access-read-root "$rigTmp" ) > "$rigTmp/out" 2> "$rigTmp/err"
}
rigLine(){ ## member, the operation it was asked of -- the one plain line that refuses its start, under the tool file that owns the operation
	local lineTool=DistroAgentsTools
	case "$2" in
		--spawn-session|--spawn-prompt) lineTool=DistroAgentsDispatcher ;;
		--return-review|--accept-review|--reject-review|--request-review|--follow-up-review) lineTool=DistroAgentsItems ;;
	esac
	printf '⛔ ERROR: %s %s: %s is an identity record, and an identity record is never started: its SKILL.md says status: reference-only -- nothing was started' "$lineTool" "$2" "$1"
}
rigMade(){ ## -- what the starts so far have made: sandboxes, spawn records, board items, consoles started, posts
	printf '%s %s %s %s %s\n' "$( find "$rigWs/.local/agents/spawned" -mindepth 1 -maxdepth 1 ! -name '.*' 2> /dev/null | LC_ALL=C grep -c . || : )" "$( find "$rigWs/.local/agents/spawned" -mindepth 2 -maxdepth 2 -name '*.spawn.md' 2> /dev/null | LC_ALL=C grep -c . || : )" \
		"$( find "$rigData/board" -type f 2> /dev/null | LC_ALL=C grep -c . || : )" "$( find "$rigScenarioDir" -maxdepth 1 -name 'brief.*' | LC_ALL=C grep -c . || : )" "$( LC_ALL=C grep -c '^chat.postMessage ' "$rigScenarioDir/calls" 2> /dev/null || : )"
}
rigConsolesAre(){ ## member, count -- whether that many consoles were started as that member by now
	[ "$( find "$rigScenarioDir" -maxdepth 1 -name "brief.$1.*" | LC_ALL=C grep -c . || : )" = "$2" ]
}
rigSettle(){ ## -- every run started so far has closed its record, so what a later scenario counts stands still
	local settleLeft=90
	while LC_ALL=C grep -l -x 'status: spawn-started' "$rigWs"/.local/agents/spawned/*/*.spawn.md > /dev/null 2>&1 && [ "$settleLeft" -gt 0 ] ; do sleep 1 ; settleLeft=$(( settleLeft - 1 )) ; done
	sleep 1
}

echo "-- the spawn proxy, which every start goes through --"
rigRun "$rigProxy" keeper-myx --dispatch-doc:create --context rig-reference-only ; rigRc=$?
rigAssert "control: a member whose SKILL.md says status: active is started, with a session id, and the proxy does not wait" \
	"$( LC_ALL=C grep -c -x 'status: active' "$rigSkills/keeper-myx/SKILL.md" ) $rigRc $( LC_ALL=C grep -e 'ERROR' -e 'ASSERT' "$rigTmp/err" | LC_ALL=C grep -c -v -F -- 'SystemContext.SetInputSpec' || : ) $( LC_ALL=C grep -c -e '^SESSION_ID=.' -e '^STATUS=started$' -e '^DISPATCH_ITEM=dispatch-' "$rigTmp/out" )" "1 0 0 3"
rigWaitFor 30 rigConsolesAre keeper-myx 1 || { echo "⛔ ERROR: the stand-in console never ran for the control start: $( LC_ALL=C grep -e ERROR "$rigTmp/err" | LC_ALL=C grep -v -F SetInputSpec | LC_ALL=C sed -n 1p ) -- refusing to report a result" >&2 ; exit 1 ; }
rigAssert "its console received the brief" "$( cat "$rigScenarioDir"/brief.keeper-myx.* 2> /dev/null | LC_ALL=C grep -c -x 'RIG-BRIEF-TEXT' )" "1"
rigSettle
rigMadeBefore="$( rigMade )" ; rigStoresBefore="$( find "$rigWs/.local/agents/sessions" -mindepth 1 -maxdepth 1 ! -name '.*' 2> /dev/null | LC_ALL=C grep -c . || : )"
rigAssert "control: that start made a sandbox with its record, a board item, a console and a post" "$rigMadeBefore" "1 1 1 1 1"
rigRun "$rigProxy" human-owner --dispatch-doc:create --context rig-reference-only ; rigRc=$?
rigAssert "human-owner, whose SKILL.md says status: reference-only, is refused: rc 1, nothing on stdout, one error line, which names it and says an identity record is never started" \
	"$( LC_ALL=C grep -c -x 'status: reference-only' "$rigSkills/human-owner/SKILL.md" ) $rigRc $(( $( LC_ALL=C wc -c < "$rigTmp/out" ) )) $( LC_ALL=C grep -c -x -F -- "$( rigLine human-owner "$rigProxy" )" "$rigTmp/err" 2> /dev/null || : ) $( LC_ALL=C grep -e 'ERROR' -e 'ASSERT' "$rigTmp/err" | LC_ALL=C grep -c -v -F -- 'SystemContext.SetInputSpec' || : )" "1 1 0 1 1"
rigAssert "and it leaves nothing behind: no sandbox, no record, no item, no console, no post, and no run store" "$( rigMade ) / $( find "$rigWs/.local/agents/sessions" -mindepth 1 -maxdepth 1 ! -name '.*' 2> /dev/null | LC_ALL=C grep -c . || : )" "$rigMadeBefore / $rigStoresBefore"
rigFormsBad=""
for rigForm in "--dispatch-doc:none" "--dispatch-doc:none --wait" "--dispatch-doc:create --wait" "--dispatch-doc:create --session-new" "--dispatch-doc:create --routine-default" "--dispatch-doc:create --routine solo" "--from-stdin --dispatch-doc:create --calling-member magic-coordinator" "--dispatch-doc:create --session-thread:event-track" ; do
	rigRun "$rigProxy" human-owner $rigForm --context rig-reference-only ; rigRc=$?
	[ "$rigRc $(( $( LC_ALL=C wc -c < "$rigTmp/out" ) )) $( LC_ALL=C grep -c -x -F -- "$( rigLine human-owner "$rigProxy" )" "$rigTmp/err" 2> /dev/null || : ) $( LC_ALL=C grep -e 'ERROR' -e 'ASSERT' "$rigTmp/err" | LC_ALL=C grep -c -v -F -- 'SystemContext.SetInputSpec' || : ) $( rigMade ) / $( find "$rigWs/.local/agents/sessions" -mindepth 1 -maxdepth 1 ! -name '.*' 2> /dev/null | LC_ALL=C grep -c . || : )" = "1 0 1 1 $rigMadeBefore / $rigStoresBefore" ] \
		|| rigFormsBad="$rigFormsBad [$rigForm: rc $rigRc, made $( rigMade ), $( LC_ALL=C grep -e ERROR "$rigTmp/err" | LC_ALL=C grep -v -F SetInputSpec | LC_ALL=C sed -n 1p )]"
done
rigAssert "in every form of the call: waited for or not, with or without a dispatch item, a session of its own, a routine, a calling member, a session that starts alone" "${rigFormsBad:-each refused, nothing left}" "each refused, nothing left"
rigRun "$rigProxy" keeper-ref --dispatch-doc:create --context rig-reference-only ; rigRc=$?
rigAssert "any member whose SKILL.md says so is refused the same: by that line of its file, not by its name" "$rigRc $( LC_ALL=C grep -c -x -F -- "$( rigLine keeper-ref "$rigProxy" )" "$rigTmp/err" 2> /dev/null || : ) $( rigMade )" "1 1 $rigMadeBefore"
rigRun "$rigProxy" keeper-thereref --dispatch-doc:create --context rig-reference-only ; rigRc=$?
rigAssert "a member set up only in another workspace of the machine is refused by its SKILL.md there" \
	"$( [ -e "$rigSkills/keeper-thereref" ] && echo here || echo not-here ) $( LC_ALL=C grep -c -x 'status: reference-only' "$rigThereSkills/keeper-thereref/SKILL.md" ) $rigRc $( LC_ALL=C grep -c -x -F -- "$( rigLine keeper-thereref "$rigProxy" )" "$rigTmp/err" 2> /dev/null || : ) $( LC_ALL=C grep -e 'ERROR' -e 'ASSERT' "$rigTmp/err" | LC_ALL=C grep -c -v -F -- 'SystemContext.SetInputSpec' || : ) $( rigMade )" "not-here 1 1 1 1 $rigMadeBefore"
printf -- '---\nname: keeper-ref\nstatus: active\n---\n\n# keeper-ref\n' > "$rigSkills/keeper-ref/SKILL.md"
rigRun "$rigProxy" keeper-ref --dispatch-doc:create --context rig-reference-only ; rigRc=$?
rigAssert "control: the same member with status: active starts" "$rigRc $( LC_ALL=C grep -e 'ERROR' -e 'ASSERT' "$rigTmp/err" | LC_ALL=C grep -c -v -F -- 'SystemContext.SetInputSpec' || : ) $( LC_ALL=C grep -c -e '^STATUS=started$' "$rigTmp/out" )" "0 0 1"
printf -- '---\nname: keeper-ref\nstatus: reference-only\n---\n\n# keeper-ref\n' > "$rigSkills/keeper-ref/SKILL.md"
rigRun "$rigProxy" keeper-plain --dispatch-doc:create --context rig-reference-only ; rigRc=$?
rigAssert "control: a member with no SKILL.md starts: nothing says it is an identity record" "$( [ -e "$rigSkills/keeper-plain/SKILL.md" ] && echo has-skill-file || echo no-skill-file ) $rigRc $( LC_ALL=C grep -c -e '^STATUS=started$' "$rigTmp/out" )" "no-skill-file 0 1"
rigRun "$rigProxy" magic-team --dispatch-doc:create --context rig-reference-only ; rigRc=$?
rigAssert "the team's own entry, whose status is active, is no identity record and is not refused as one: the rule of its own refuses it, in its own line, and nothing is started" \
	"$( LC_ALL=C grep -c -x 'status: active' "$rigSkills/magic-team/SKILL.md" ) $rigRc $( LC_ALL=C grep -c -x -F -- "$( rigLine magic-team "$rigProxy" )" "$rigTmp/err" 2> /dev/null || : ) $( LC_ALL=C grep -c -F -- 'magic-team is the team itself and no member of it' "$rigTmp/err" || : ) $( LC_ALL=C grep -c -e '^STATUS=started$' "$rigTmp/out" || : )" "1 1 0 1 0"
rigRun "$rigProxy" rig-meta-caller --dispatch-doc:none --context rig-reference-only ; rigRc=$?
rigAssert "control: a caller that is no member, with no folder at all, starts" "$( [ -e "$rigSkills/rig-meta-caller" ] && echo has-folder || echo no-folder ) $rigRc $( LC_ALL=C grep -c -e '^STATUS=started$' "$rigTmp/out" )" "no-folder 0 1"
rigSettle

echo "-- --spawn-session --"
rigMadeBefore="$( rigMade )" ; rigStoresBefore="$( find "$rigWs/.local/agents/sessions" -mindepth 1 -maxdepth 1 ! -name '.*' 2> /dev/null | LC_ALL=C grep -c . || : )"
rigSession="--spawn-session"
rigRun "$rigSession" --routine solo human-owner ; rigRc=$?
rigAssert "the member named: refused in that line, rc 1, no session id, and nothing left behind" \
	"$rigRc $( LC_ALL=C grep -c '^SESSION_ID=' "$rigTmp/out" || : ) $( LC_ALL=C grep -c -F -- 'human-owner is an identity record, and an identity record is never started: its SKILL.md says status: reference-only -- nothing was started' "$rigTmp/err" || : ) $( LC_ALL=C grep -e 'ERROR' -e 'ASSERT' "$rigTmp/err" | LC_ALL=C grep -c -v -F -- 'SystemContext.SetInputSpec' || : ) $( rigMade ) / $( find "$rigWs/.local/agents/sessions" -mindepth 1 -maxdepth 1 ! -name '.*' 2> /dev/null | LC_ALL=C grep -c . || : )" "1 0 1 1 $rigMadeBefore / $rigStoresBefore"
rigRun "$rigSession" --routine owner ; rigRc=$?
rigAssert "no member named, and a routine whose executors name it: refused in that line, and nothing left behind" \
	"$( LC_ALL=C grep -c -x 'executors: human-owner' "$rigSkills/keeper-myx/keeper-myx.owner.routine.md" ) $rigRc $( LC_ALL=C grep -c '^SESSION_ID=' "$rigTmp/out" || : ) $( LC_ALL=C grep -c -x -F -- "$( rigLine human-owner "$rigSession" )" "$rigTmp/err" 2> /dev/null || : ) $( LC_ALL=C grep -e 'ERROR' -e 'ASSERT' "$rigTmp/err" | LC_ALL=C grep -c -v -F -- 'SystemContext.SetInputSpec' || : ) $( rigMade ) / $( find "$rigWs/.local/agents/sessions" -mindepth 1 -maxdepth 1 ! -name '.*' 2> /dev/null | LC_ALL=C grep -c . || : )" "1 1 0 1 1 $rigMadeBefore / $rigStoresBefore"
rigRun "$rigSession" --routine solo keeper-myx human-owner ; rigRc=$?
rigAssert "two members named, the second an identity record: neither is started, the first one too, and nothing is left behind" \
	"$rigRc $( LC_ALL=C grep -c '^SESSION_ID=' "$rigTmp/out" || : ) $( LC_ALL=C grep -c -x -F -- "$( rigLine human-owner "$rigSession" )" "$rigTmp/err" 2> /dev/null || : ) $( LC_ALL=C grep -e 'ERROR' -e 'ASSERT' "$rigTmp/err" | LC_ALL=C grep -c -v -F -- 'SystemContext.SetInputSpec' || : ) $( rigMade ) / $( find "$rigWs/.local/agents/sessions" -mindepth 1 -maxdepth 1 ! -name '.*' 2> /dev/null | LC_ALL=C grep -c . || : )" "1 0 1 1 $rigMadeBefore / $rigStoresBefore"
rigRun "$rigSession" --routine both ; rigRc=$?
rigAssert "a routine whose executors are an acting member and an identity record: neither is started" \
	"$( LC_ALL=C grep -c -x 'executors: keeper-myx, human-owner' "$rigSkills/keeper-myx/keeper-myx.both.routine.md" ) $rigRc $( LC_ALL=C grep -c -x -F -- "$( rigLine human-owner "$rigSession" )" "$rigTmp/err" 2> /dev/null || : ) $( LC_ALL=C grep -e 'ERROR' -e 'ASSERT' "$rigTmp/err" | LC_ALL=C grep -c -v -F -- 'SystemContext.SetInputSpec' || : ) $( rigMade ) / $( find "$rigWs/.local/agents/sessions" -mindepth 1 -maxdepth 1 ! -name '.*' 2> /dev/null | LC_ALL=C grep -c . || : )" "1 1 1 1 $rigMadeBefore / $rigStoresBefore"
rigConsolesBefore="$( find "$rigScenarioDir" -maxdepth 1 -name 'brief.keeper-myx.*' | LC_ALL=C grep -c . || : )"
rigRun "$rigSession" --routine solo ; rigRc=$?
rigAssert "control: a routine whose executor is an acting member starts it" "$rigRc $( LC_ALL=C grep -e 'ERROR' -e 'ASSERT' "$rigTmp/err" | LC_ALL=C grep -c -v -F -- 'SystemContext.SetInputSpec' || : ) $( LC_ALL=C grep -c -e '^SESSION_ID=.' -e '^MEMBERS=keeper-myx$' "$rigTmp/out" )" "0 0 2"
rigWaitFor 30 rigConsolesAre keeper-myx "$(( rigConsolesBefore + 1 ))"
rigAssert "and its console runs" "$(( $( find "$rigScenarioDir" -maxdepth 1 -name 'brief.keeper-myx.*' | LC_ALL=C grep -c . || : ) - rigConsolesBefore ))" "1"
rigSettle

echo "-- the harness tool Agent --"
rigMadeBefore="$( rigMade )"
rigAgent '{"agent":"human-owner","prompt":"RIG-AGENT-TASK"}' ; rigRc=$?
rigAssert "the tool answers, once, that the spawn failed and no helper runs, with that line as what the operation reported" \
	"$( LC_ALL=C grep -c -F -- 'ERROR: the spawn failed (rc=1) and NO helper session is running.' "$rigTmp/out" || : ) $( LC_ALL=C grep -c -x -F -- "$( rigLine human-owner "$rigProxy" )" "$rigTmp/out" 2> /dev/null || : ) $( LC_ALL=C grep -c -F -- 'Spawned as' "$rigTmp/out" || : )" "1 1 0"
rigAssert "and nothing is left behind: no sandbox, no record, no item, no console, no post" "$( rigMade )" "$rigMadeBefore"
rigConsolesBefore="$( find "$rigScenarioDir" -maxdepth 1 -name 'brief.keeper-myx.*' | LC_ALL=C grep -c . || : )"
rigAgent '{"agent":"keeper-myx","prompt":"RIG-AGENT-TASK"}' ; rigRc=$?
rigAssert "control: the tool starts an acting member" "$( LC_ALL=C grep -c -F -- 'Spawned as keeper-myx.' "$rigTmp/out" || : ) $( LC_ALL=C grep -c -F -- 'ERROR: the spawn failed' "$rigTmp/out" || : )" "1 0"
rigWaitFor 60 rigConsolesAre keeper-myx "$(( rigConsolesBefore + 1 ))"
rigAssert "and its console receives the prompt" "$(( $( find "$rigScenarioDir" -maxdepth 1 -name 'brief.keeper-myx.*' | LC_ALL=C grep -c . || : ) - rigConsolesBefore )) $( cat "$rigScenarioDir"/brief.keeper-myx.* 2> /dev/null | LC_ALL=C grep -c -x 'RIG-AGENT-TASK' )" "1 1"
rigSettle

echo "-- the console's own operations --"
rigMadeBefore="$( rigMade )" ; rigStoresBefore="$( find "$rigWs/.local/agents/sessions" -mindepth 1 -maxdepth 1 ! -name '.*' 2> /dev/null | LC_ALL=C grep -c . || : )"
rigRun --manager-spawn-member human-owner ; rigRc=$?
rigAssert "--manager-spawn-member refuses in the same line, under its own name, and leaves nothing behind" \
	"$rigRc $(( $( LC_ALL=C wc -c < "$rigTmp/out" ) )) $( LC_ALL=C grep -c -x -F -- "$( rigLine human-owner --manager-spawn-member )" "$rigTmp/err" 2> /dev/null || : ) $( LC_ALL=C grep -e 'ERROR' -e 'ASSERT' "$rigTmp/err" | LC_ALL=C grep -c -v -F -- 'SystemContext.SetInputSpec' || : ) $( rigMade ) / $( find "$rigWs/.local/agents/sessions" -mindepth 1 -maxdepth 1 ! -name '.*' 2> /dev/null | LC_ALL=C grep -c . || : )" "1 0 1 1 $rigMadeBefore / $rigStoresBefore"
rigRun --manager-routine-list ; rigRc=$?
rigAssert "--manager-routine-list says not-startable, with the reason in words, for a routine whose executors name an identity record" \
	"$rigRc | $( LC_ALL=C awk -F'\t' -v wantName=keeper-myx.owner.routine.md '$1 == "routine" && $2 == wantName { print $4, $5, $9 ; }' "$rigTmp/out" )" "0 | not-startable human-owner its_executor_human-owner_is_an_identity_record,_which_is_never_started"
rigAssert "and for one whose executors name it beside an acting member; a routine of acting members alone reads startable" \
	"$( LC_ALL=C awk -F'\t' -v wantName=keeper-myx.both.routine.md '$1 == "routine" && $2 == wantName { print $4, $5, $9 ; }' "$rigTmp/out" ) | $( LC_ALL=C awk -F'\t' -v wantName=keeper-myx.solo.routine.md '$1 == "routine" && $2 == wantName { print $4, $5, $9 ; }' "$rigTmp/out" )" "not-startable keeper-myx,_human-owner its_executor_human-owner_is_an_identity_record,_which_is_never_started | startable keeper-myx -"

echo "-- the check is one --"
rigCode(){ ## include name -- its lines that are no comment
	LC_ALL=C grep -v '^[[:space:]]*#' "$( find "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib" "$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib" -mindepth 2 -maxdepth 2 -name "$1" 2> /dev/null | LC_ALL=C sed -n 1p )" 2> /dev/null
}
rigAssert "one function says what a reference-only member is and one refuses a start, each defined once, in the include of the member directory" \
	"$( cat "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.include "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.sh | LC_ALL=C grep -c -E '^AgentsToolsTeamMemberReferenceOnly\(\)\{' || : ) $( cat "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.include "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.sh | LC_ALL=C grep -c -E '^AgentsToolsTeamMemberStartCheck\(\)\{' || : ) $( LC_ALL=C grep -c -E '^AgentsToolsTeamMember(ReferenceOnly|StartCheck)\(\)\{' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.TeamRegistry.include || : )" "1 1 2"
rigAssert "the refusal's line is written once, in that function" "$( cat "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.include "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/*.sh | LC_ALL=C grep -c -F -- 'an identity record is never started' || : )" "1"
rigAssert "the spawn proxy asks it once, of the member it is about to start, before it reads its brief or makes anything" \
	"$( rigCode AgentsTools.InternOpAgentSpawnProxy.include | LC_ALL=C grep -c -e 'AgentsToolsTeamMemberStartCheck "\$callerName"' || : ) $( rigCode AgentsTools.InternOpAgentSpawnProxy.include | LC_ALL=C awk '/^\t--intern-op-agent-spawn-proxy\)/ { armOn = 1 ; } ! armOn { next ; } /AgentsToolsTeamMemberStartCheck "/ && ! askedAt { askedAt = NR ; } /spawnContext="\$\( cat \)"/ && ! readAt { readAt = NR ; } /mkdir -p/ && ! madeAt { madeAt = NR ; } END { print ( askedAt && readAt && madeAt && askedAt < readAt && askedAt < madeAt ) ? "first" : "not first: asked " askedAt ", brief " readAt ", made " madeAt ; }' )" "1 first"
rigAssert "--manager-spawn-member and --spawn-session ask the same function, once each, and neither reads a SKILL.md itself" \
	"$( rigCode AgentsTools.ManagerSpawn.include | LC_ALL=C grep -c -e 'AgentsToolsTeamMemberStartCheck "' || : ) $( rigCode AgentsTools.MagicSpawnSession.include | LC_ALL=C grep -c -e 'AgentsToolsTeamMemberStartCheck "' || : ) $( rigCode AgentsTools.ManagerSpawn.include | LC_ALL=C grep -c -e 'reference-only' -e 'SKILL\.md' || : ) $( rigCode AgentsTools.MagicSpawnSession.include | LC_ALL=C grep -c -e 'reference-only' -e 'SKILL\.md' || : )" "1 1 0 0"
rigAssert "--manager-routine-list asks the function that says what such a member is, and reads no SKILL.md itself" \
	"$( rigCode AgentsTools.ManagerRoutine.include | LC_ALL=C grep -c -e 'AgentsToolsTeamMemberReferenceOnly "' || : ) $( rigCode AgentsTools.ManagerRoutine.include | LC_ALL=C grep -c -e 'reference-only' -e 'SKILL\.md' || : )" "1 0"

rigSettle
if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ SPAWN REFERENCE ONLY CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'SPAWN_REFERENCE_ONLY: OK (%d assertions, offline)\n' "$rigPasses"
