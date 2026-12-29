#!/usr/bin/env bash
## Behavioural check on what one call of the tooling parses (code-craft "Each call runs only its own path"): the front door's
## error-only call, the permission gate, the ask, the start/spawn and the Wait round, each measured on a call of its own in a rig
## of its own, against the budget taken when each was measured. The entry's own body is read by bash as it goes, not sourced
## whole, so the budget counts the sourced files. Held, run and not read: the call is traced with bash -x, every
## `+ . <file>` line is a file the call parsed, and its bytes are the file's own.
## Red recipe: the unsplit shape sources AgentsTools.MemberWorkspace.decl.include, AgentsTools.Settings.decl.include and
## AgentsTools.CallerCheck.decl.include on every call and reads 115,103 bytes against a budget of 80,000; a call that pipes a table
## through awk, greps a store or shells a `tr` reads as a process breach, which is what the fork rows hold; the control trace
## naming one large file must read as a breach, and the clean one as none.
## Offline: one traced call, one awk pass; no store is read or written.
##
## TWO PERCENTAGES beside the budget, per call path, over every bash process of the call. A path fails above 13% never-run bytes or above
## 29% unrelated lines; the targets are 7% and 17%. Each process reads AgentsCallPathTrace.bash-env.sh as its BASH_ENV, and
## AgentsCallPathProfile.awk reads its rows.
## unrelated bytes parsed %: bytes of code the call never runs (a function no process of it entered, a whole file no line of which ran),
##   over all bytes parsed; a file parsed twice counts twice.
## unrelated lines executed %: lines whose effect the call does not use, over all lines executed; a line counts each time it runs. They are
##   loads and load guards with nothing used after them, assignments never read, tests that ran nothing, and case arms above the one taken.
## What the instrument cannot see: a process started as sh, or with a cleared environment; bytes of awk programs, bash -c and eval text;
## whether work done before an early exit should have come after it (only its unread values and unused loads show); a command or function
## whose output or result nobody uses; a value read by indirection (${!name}), by a name held in a string, or from the environment by a
## program; arms of a one-line case, and of a case whose taken arm is empty. A check that guards an error and does not fire counts as
## unrelated. A file's function ends at the closing brace of its own indent. PIPESTATUS is kept for its first two stages only.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"

rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigEntry="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigBudget=80000
rigFileCap=16000
## An error-only call never needs these: a member operation's workspace, the settings reader, the caller-check layer, the help text.
rigAbsent="AgentsTools.MemberWorkspace.decl.include AgentsTools.Settings.decl.include AgentsTools.CallerCheck.decl.include Help.DistroAgentsTools.exec.include"
rigPresent="AgentsContext.decl.include AgentsContext.UseAgentsTools.exec.include"

[ -f "$rigEntry" ] || { echo "⛔ ERROR: AgentsCallPathIsolationCheck: no front door at $rigEntry -- refusing to report a result" >&2 ; exit 1 ; }
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsCallPathIsolationCheck )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT

## The classifier: the call's verbatim sources, counted once each, with the total, the files past the cap, the absent ones the
## call did parse, and the present ones it did not. One awk process, no fork a file.
rigClassify(){ ## trace file, budget, cap, absent names, present names
	LC_ALL=C awk -v budgetBytes="$2" -v capBytes="$3" -v absentText="$4" -v presentText="$5" -f "$rigPackage/sh-test/harness/AgentsTraceSourceClassify.awk" "$1"
}

rigTraceEnv="$rigPackage/sh-test/harness/AgentsCallPathTrace.bash-env.sh"
rigProfile(){ ## rows file, paths left out
	LC_ALL=C awk -v skipText="$2" -v bytesLimit=13 -v linesLimit=29 -f "$rigPackage/sh-test/harness/AgentsCallPathProfile.awk" "$1"
}
mkdir -p "$rigTmp/store.error" || exit 1

## The call: one error-only run, traced. Nothing of it is run besides the dispatch and its refusal.
( cd "$MMDAPP" && env -i BASH_ENV="$rigTraceEnv" RIG_CALL_LINES="$rigTmp/store.error/lines" HOME="${HOME:-$MMDAPP/.local/temp}" PATH="$PATH" MMDAPP="$MMDAPP" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="${MDLT_OPTION:-}" MYXROOT="${MYXROOT:-}" \
	bash -x "$rigEntry" --intern-no-such-operation ) > /dev/null 2> "$rigTmp/trace" || :

rigSaid="$( rigClassify "$rigTmp/trace" "$rigBudget" "$rigFileCap" "$rigAbsent" "$rigPresent" )" || rigSaid="the classifier did not run"
echo "  -- the call: $rigSaid"

## THE INSTRUMENT: the classifier's two directions, on traces made here: one naming a file past the cap, one naming none.
head -c $(( rigBudget + 1024 )) /dev/zero | LC_ALL=C tr '\0' 'x' > "$rigTmp/big.include"
printf '++ . %s\n++ . %s\n' "$rigTmp/big.include" "$rigTmp/missing.include" > "$rigTmp/trace.breach"
printf '++ . %s\n' "$rigPackage/sh-lib/harness/AgentsContext.decl.include" > "$rigTmp/trace.clean"
rigSaidBreach="$( rigClassify "$rigTmp/trace.breach" "$rigBudget" "$rigFileCap" "" "" )" || rigSaidBreach="the classifier did not run"
rigSaidClean="$( rigClassify "$rigTmp/trace.clean" "$rigBudget" "$rigFileCap" "" "" )" || rigSaidClean="the classifier did not run"
echo "  -- control, a file past the cap: $rigSaidBreach"
echo "  -- control, a trace within it:   $rigSaidClean"

## THE WORST PATH, START/SPAWN: measured in a rig of its own, since a working workspace takes a different branch of it (a store it has,
## the rig does not). The budget is what the rig measured when this section was written, plus 30,000 bytes.
## The processes a path's traced call started: an external command a builtin could do is a breach of "a call path starts no process".
rigForksOf(){ ## store name
	grep -cE '^[+]+ (awk|grep|sed|wc|cut|sort|head|tail|tr|find|cat|date|ps) ' "$rigTmp/store.$1/trace"
}

## A CALL ON A PATH OF ITS OWN: a fresh store per call, since a working workspace takes a different branch of some of them, and the
## call refuses for its missing arguments, so only the load and the refusal run. Prints the classifier's line.
rigPathCallEnv=()
rigPathCall(){ ## tool script, store name, budget, arguments...
	local callTool="$rigPackage/sh-scripts/$1" callStore="$rigTmp/store.$2" callBudget="$3"
	shift 3
	mkdir -p "$callStore/.local/agents" "$callStore/home" || return 1
	## A working workspace already keeps the common-options index, so it is built here, untraced, and the traced call measures the warm path.
	( cd "$callStore" && env -i HOME="$callStore/home" PATH="$PATH" MMDAPP="$callStore" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsCommonSyntax.decl.include" && AgentsCommonSyntax DistroAgentsTools.fn.sh --help' ) > /dev/null 2>&1 || :
	( cd "$callStore" && env -i BASH_ENV="$rigTraceEnv" RIG_CALL_LINES="$callStore/lines" HOME="$callStore/home" PATH="$PATH" MMDAPP="$callStore" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="${MDLT_OPTION:-}" MYXROOT="${MYXROOT:-}" ${rigPathCallEnv[@]+"${rigPathCallEnv[@]}"} bash -x "$callTool" "$@" ) > /dev/null 2> "$callStore/trace" || :
	rigClassify "$callStore/trace" "$callBudget" "$rigFileCap" "" ""
}
rigSpawnBudget=128000 rigPermissionBudget=128000 rigAskBudget=128000 rigWaitBudget=128000 rigScheduleBudget=128000 rigDutyBudget=128000
rigSaidSpawn="$( rigPathCall DistroAgentsTools.fn.sh spawn "$rigSpawnBudget" --intern-op-agent-spawn-proxy )" ; echo "  -- start/spawn: $rigSaidSpawn forks=$( rigForksOf "spawn" )"
rigSaidPermission="$( rigPathCall DistroAgentsTools.fn.sh permission "$rigPermissionBudget" --intern-op-permission-grant-consume )" ; echo "  -- permission gate: $rigSaidPermission forks=$( rigForksOf "permission" )"
rigSaidAsk="$( rigPathCall DistroAgentsTools.fn.sh ask "$rigAskBudget" --intern-op-pending-reply-collect )" ; echo "  -- ask: $rigSaidAsk forks=$( rigForksOf "ask" )"
rigSaidWait="$( rigPathCall DistroAgentsSession.fn.sh wait "$rigWaitBudget" --wait-for-input )" ; echo "  -- Wait round: $rigSaidWait forks=$( rigForksOf "wait" )"
rigSaidSchedule="$( rigPathCall DistroAgentsDispatcher.fn.sh schedule "$rigScheduleBudget" --spawn-prompt )" ; echo "  -- schedule operation: $rigSaidSchedule forks=$( rigForksOf "schedule" )"
## A REAL START through the proxy, waited, with a stub console that records its brief and a stub curl: the whole start is parsed, where the call above refuses at its top.
rigStartBudget=128000
rigStartStore="$rigTmp/store.start"
mkdir -p "$rigStartStore/ws/.local/.agents" "$rigStartStore/bin" "$rigStartStore/skills/magic-team" "$rigStartStore/skills/keeper-myx" "$rigStartStore/skills/magic-coordinator" || exit 1
printf 'SPAWN_TIER_NORMAL=rig-cli\n' > "$rigStartStore/ws/.local/.agents/magic-team.agent.env"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigStartStore/ws/.local/.agents/preset-rig-cli.agent.env"
rigBoardStates "$rigStartStore/data" backlog
cp "$rigPackage/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigStartStore/bin/curl" && chmod +x "$rigStartStore/bin/curl" || exit 1
printf '%s\n' '#!/usr/bin/env bash' '## --cli-configured stand-in: writes MDAT_SPAWN_LAUNCH_MARKER and records the context.' 'cat > "$RIG_SCENARIO/brief"' 'printf "📦 PostHandback\n"' 'printf "rig-cli\n" > "$MDAT_SPAWN_LAUNCH_MARKER"' > "$rigStartStore/ws/DistroAgentsConsole.sh"
chmod +x "$rigStartStore/ws/DistroAgentsConsole.sh"
printf '# rig armed\n' | tee "$rigStartStore/skills/keeper-myx/keeper-myx.armed.md" "$rigStartStore/skills/magic-coordinator/magic-coordinator.armed.md" > /dev/null
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigStartStore/skills/magic-coordinator/magic-coordinator.basic.md"
( env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigStartStore" PATH="$rigStartStore/bin:$PATH" MMDAPP="$rigStartStore/ws" MDAT_DATA_ROOT="$rigStartStore/data" MDAT_SKILLSET_ROOT="$rigStartStore/skills" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_SCENARIO="$rigStartStore" RIG_TRACE_ENV="$rigTraceEnv" RIG_CALL_LINES="$rigStartStore/lines" \
	bash -c 'cd "$MMDAPP" && BASH_ENV="$RIG_TRACE_ENV" bash -x "$1" --intern-op-agent-spawn-proxy keeper-myx --dispatch-doc:none --wait --context rig-call-path <<< "rig brief"' rig-start "$rigEntry" ) > "$rigStartStore/out" 2> "$rigStartStore/trace" || :
rigSaidStart="$( rigClassify "$rigStartStore/trace" "$rigStartBudget" "$rigFileCap" "" "" )" || rigSaidStart="the classifier did not run"
echo "  -- real start: $rigSaidStart launched=$( [ -s "$rigStartStore/brief" ] && echo yes || echo no )"
## A WORK-DUTY ROUND, with the sources its routine declares (magic-coordinator.work-duty.routine.md, wait-sources), one round at timeout 0.
rigDutyArgs=()
for rigDutySource in \
	inquiries:magic-coordinator tagged:magic-coordinator mentions:magic-coordinator dms:magic-coordinator wake:magic-coordinator \
	board:backlog board:pending board:running board:review board:blocked board:parked ; do
	rigDutyArgs+=( --wait-source "$rigDutySource" )
done
rigSaidDuty="$( rigPathCall DistroAgentsSession.fn.sh duty "$rigDutyBudget" --wait-for-input --team-member magic-coordinator "${rigDutyArgs[@]}" --wait-timeout 0 )" ; echo "  -- work-duty round: $rigSaidDuty forks=$( rigForksOf "duty" )"
rigLoadsOf(){ ## store name, include file name -- how many times the traced call sourced that file
	LC_ALL=C grep -cE "^[+]+ (\.|source) [^ ]*/${2//./[.]}\$" "$rigTmp/store.$1/trace"
}
## The work-duty Wait round, a call a duty makes constantly, parses neither the comms reader (SessionComms) nor the chat readers and writers (SessionChat).
rigWorkTrace="$rigTmp/store.workwait/trace"
rigSaidWork="$( rigPathCall DistroAgentsSession.fn.sh workwait "$rigWaitBudget" --wait-for-input --team-member magic-developer --wait-default --wait-session-id rig-session --wait-timeout 0 )" ; echo "  -- work-duty Wait round: $rigSaidWork forks=$( rigForksOf "workwait" )"
## The same Wait with the member inferred from the environment instead of named: CommonOptionsCommonRun places it and re-enters.
rigPathCallEnv=( MDAT_SPAWN_AGENT=magic-developer )
rigSaidWorkInferred="$( rigPathCall DistroAgentsSession.fn.sh waitinferred "$rigWaitBudget" --wait-for-input --wait-default --wait-session-id rig-session --wait-timeout 0 )" ; echo "  -- inferred-member Wait round: $rigSaidWorkInferred forks=$( rigForksOf "waitinferred" )"
rigPathCallEnv=()
rigWorkComms="$( rigClassify "$rigWorkTrace" "$rigWaitBudget" "$rigFileCap" "AgentsTools.SessionComms.decl.include" "AgentsTools.MemberWaitRun.exec.include" )" || rigWorkComms="the classifier did not run"
rigWorkChat="$( rigClassify "$rigWorkTrace" "$rigWaitBudget" "$rigFileCap" "AgentsTools.SessionChat.decl.include" "AgentsTools.MemberWaitRun.exec.include" )" || rigWorkChat="the classifier did not run"
rigWorkLean="$( rigClassify "$rigWorkTrace" "$rigWaitBudget" "$rigFileCap" "AgentsTools.CliService.decl.include AgentsTools.ConfigOption.decl.include AgentsTools.MemberCommsSlack.decl.include AgentsTools.SessionThreads.decl.include AgentsTools.SessionStore.decl.include AgentsTools.SessionStore.Paths.decl.include AgentsTools.MemberWaitOwed.exec.include AgentsTools.MemberWaitProbed.exec.include AgentsTools.MemberWaitCoreSeenDrop.decl.include AgentsTools.MemberWaitActivityIdle.decl.include AgentsTools.MemberWaitRemind.decl.include" "AgentsTools.MemberWaitRun.exec.include" )" || rigWorkLean="the classifier did not run"
printf '++ . %s\n++ . %s\n' "$rigPackage/sh-lib/session/AgentsTools.SessionComms.decl.include" "$rigPackage/sh-lib/session/AgentsTools.SessionChat.decl.include" > "$rigTmp/trace.heavy"
rigHeavyComms="$( rigClassify "$rigTmp/trace.heavy" "$rigWaitBudget" "$rigFileCap" "AgentsTools.SessionComms.decl.include" "" )" || rigHeavyComms="the classifier did not run"
rigHeavyChat="$( rigClassify "$rigTmp/trace.heavy" "$rigWaitBudget" "$rigFileCap" "AgentsTools.SessionChat.decl.include" "" )" || rigHeavyChat="the classifier did not run"

rigPasses=0 rigFails=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 )) ; fi
}
rigField(){ ## the classifier's line, the field's name -- its value
	printf '%s\n' "$1" | LC_ALL=C tr ' ' '\n' | LC_ALL=C sed -n "s/^$2=//p" | sed -n 1p
}
rigAssert "an error-only call sources no more than ${rigBudget} bytes (the unsplit shape sourced 115,103)" "$( rigField "$rigSaid" budget )" "kept"
rigAssert "no file it parses is past the ${rigFileCap}-byte cap" "$( rigField "$rigSaid" over-cap )" "0"
rigAssert "it parses nothing of a member operation, the settings reader, the caller check or the help" "$( rigField "$rigSaid" parsed-what-it-should-not )" "0"
rigAssert "it parses the front door and the harness context" "$( rigField "$rigSaid" parsed-what-it-must )" "2"
rigAssert "control: a trace naming a file past the cap reads as a breach" "$( rigField "$rigSaidBreach" over-cap )/$( rigField "$rigSaidBreach" budget )" "1/over"
rigAssert "the start/spawn path sources no more than ${rigSpawnBudget} bytes in a rig" "$( rigField "$rigSaidSpawn" budget )" "kept"
rigAssert "the permission gate sources no more than ${rigPermissionBudget} bytes in a rig" "$( rigField "$rigSaidPermission" budget )" "kept"
rigAssert "the ask path sources no more than ${rigAskBudget} bytes in a rig" "$( rigField "$rigSaidAsk" budget )" "kept"
rigAssert "the Wait round sources no more than ${rigWaitBudget} bytes in a rig" "$( rigField "$rigSaidWait" budget )" "kept"
rigAssert "the real start reached the console, so the row below measures a start and not a refusal" "$( [ -s "$rigStartStore/brief" ] && echo yes || echo no )" "yes"
rigAssert "the real start sources no more than ${rigStartBudget} bytes in a rig" "$( rigField "$rigSaidStart" budget )" "kept"
rigAssert "the work-duty Wait round sources no more than ${rigWaitBudget} bytes in a rig" "$( rigField "$rigSaidWork" budget )" "kept"
rigAssert "the work-duty round sources no more than ${rigDutyBudget} bytes in a rig" "$( rigField "$rigSaidDuty" budget )" "kept"
rigAssert "no error-only call starts a process of its own" "$( grep -cE '^[+]+ (awk|grep|sed|wc|cut|sort|head|tail|tr|find|cat|date|ps) ' "$rigTmp/trace" )" "0"
rigAssert "the permission gate and the ask start no process" "$( rigForksOf permission )$( rigForksOf ask )" "00"
rigAssert "the start/spawn path starts at most the one date it stamps with" "$( rigForksOf spawn )" "1"
rigAssert "the schedule operation sources no more than ${rigScheduleBudget} bytes in a rig" "$( rigField "$rigSaidSchedule" budget )" "kept"
rigAssert "the Wait round and the schedule operation start at most two processes each" "$( [ "$( rigForksOf wait )" -le 2 ] && [ "$( rigForksOf schedule )" -le 2 ] && printf 'yes' || printf 'wait %s schedule %s' "$( rigForksOf wait )" "$( rigForksOf schedule )" )" "yes"
rigAssert "a work-duty round loads the TTL table once, whatever its number of sources" "$( rigLoadsOf duty AgentsTools.SourceTtl.decl.include )" "1"
rigAssert "control: the same round loads the Wait's core once" "$( rigLoadsOf duty AgentsTools.MemberWaitCore.decl.include )" "1"
rigAssert "a work-duty round loads no decision-record code: its board folders come from the board's states" "$( rigLoadsOf duty AgentsTools.ItemDecisions.decl.include )" "0"
rigAssert "control: a trace within the cap reads as clean" "$( rigField "$rigSaidClean" over-cap )/$( rigField "$rigSaidClean" budget )" "0/kept"
rigAssert "the work-duty Wait round reached the Wait's run file, so the rows below measure a round and not a refusal" "$( rigField "$rigWorkComms" parsed-what-it-must )" "1"
rigAssert "the work-duty Wait round does not parse AgentsTools.SessionComms.decl.include" "$( rigField "$rigWorkComms" parsed-what-it-should-not )" "0"
rigAssert "the work-duty Wait round does not parse AgentsTools.SessionChat.decl.include" "$( rigField "$rigWorkChat" parsed-what-it-should-not )" "0"
rigAssert "the work-duty Wait round parses only its floor pieces: no service, thread or source-store helpers, and no Owed, Probed, SeenDrop, ActivityIdle or Remind" "$( rigField "$rigWorkLean" parsed-what-it-should-not )" "0"
rigAssert "control: that same trace reaches the Wait run file" "$( rigField "$rigWorkLean" parsed-what-it-must )" "1"
rigAssert "control: a trace naming AgentsTools.SessionComms.decl.include and AgentsTools.SessionChat.decl.include reads each as parsed" "$( rigField "$rigHeavyComms" parsed-what-it-should-not )$( rigField "$rigHeavyChat" parsed-what-it-should-not )" "11"
rigAssert "a member-fronted Wait sources the front door once" "$( rigLoadsOf workwait AgentsContext.FrontDoor.exec.include )" "1"
rigAssert "an inferred-member Wait sources the front door once" "$( rigLoadsOf waitinferred AgentsContext.FrontDoor.exec.include )" "1"
rigAssert "the member-fronted Wait's re-entry sources the post-option checks once" "$( rigLoadsOf workwait AgentsContext.FrontDoorPost.exec.include )" "1"
rigAssert "the inferred-member Wait's re-entry sources the post-option checks once" "$( rigLoadsOf waitinferred AgentsContext.FrontDoorPost.exec.include )" "1"

## THE PERCENTAGES, per path; the threads a call left are ended first, so no row arrives while they are read.
rigControlThreadsEnd "$rigTmp"
for rigPathName in error spawn permission ask wait schedule start workwait duty ; do
	rigShares="$( rigProfile "$rigTmp/store.$rigPathName/lines" "$rigStartStore/bin/curl $rigStartStore/ws/DistroAgentsConsole.sh" )" || rigShares="the profile did not run"
	echo "  -- shares, $rigPathName: $rigShares"
	rigAssert "the shares of the $rigPathName path are taken from lines it ran" "$( [ "$( rigField "$rigShares" lines )" -gt 0 ] && echo yes || echo no )" "yes"
	rigAssert "the $rigPathName path: never-run bytes $( rigField "$rigShares" unused-bytes-pct )%, at most 13%, target 7%" "$( rigField "$rigShares" bytes-limit )" "kept"
	rigAssert "the $rigPathName path: unrelated lines $( rigField "$rigShares" unrelated-lines-pct )%, at most 29%, target 17%" "$( rigField "$rigShares" lines-limit )" "kept"
done

## THE RED of the percentages: a fixture of two processes with nothing unrelated, then one addition at a time.
rigFix="$rigTmp/profile-fixture"
mkdir -p "$rigFix" || exit 1
rigFixRun(){ ## line added to the library, line added to the script -- the profile of the fixture so built
	printf 'fixUsed(){\n\t: used\n}\n%s\n' "$1" > "$rigFix/lib.include"
	printf 'fixIdle(){\n\t: idle\n}\n' > "$rigFix/idle.include"
	printf '. "%s/lib.include"\nfixUsed\nbash "%s/child.sh"\n%s\n' "$rigFix" "$rigFix" "$2" > "$rigFix/main.sh"
	printf '. "%s/lib.include"\nfixUsed\nfalse | true\necho "${PIPESTATUS[*]}"\n' "$rigFix" > "$rigFix/child.sh"
	: > "$rigFix/lines"
	BASH_ENV="$rigTraceEnv" RIG_CALL_LINES="$rigFix/lines" bash "$rigFix/main.sh" > "$rigFix/out" 2>&1 || :
	rigProfile "$rigFix/lines" ""
}
rigBase="$( rigFixRun "" "" )"
rigAssert "control: the fixture reads both processes, nothing never run and nothing unrelated" "$( rigField "$rigBase" processes )/$( rigField "$rigBase" unused-bytes-pct )/$( rigField "$rigBase" unrelated-lines-pct )" "2/0.0/0.0"
rigAssert "the trace leaves a traced script its PIPESTATUS" "$( < "$rigFix/out" )" "1 0"
rigRed="$( rigFixRun "$( printf 'fixUnused(){\n\t: never\n}' )" "" )"
rigAssert "an unused function raises the bytes percent, counted once for each of the two parses" "$( rigField "$rigRed" unused-bytes )/$( [ "$( rigField "$rigRed" unused-bytes-pct )" != 0.0 ] && echo raised )" "48/raised"
rigAssert "control: the fixture is within both limits" "$( rigField "$rigBase" bytes-limit )/$( rigField "$rigBase" lines-limit )" "kept/kept"
rigRed="$( rigFixRun "$( printf 'fixUnused(){\n\t: %0200d\n}' 0 )" "" )"
rigAssert "never-run bytes above the limit read as over" "$( rigField "$rigRed" bytes-limit )/$( rigField "$rigRed" lines-limit )" "over/kept"
rigRed="$( rigFixRun "" "$( printf 'fixDead%s=1\n' 1 2 3 4 5 6 7 8 9 )" )"
rigAssert "unrelated lines above the limit read as over" "$( rigField "$rigRed" bytes-limit )/$( rigField "$rigRed" lines-limit )" "kept/over"
for rigCase in 'assign:an unread assignment:fixDead=1' "load:a load with nothing called:. \"$rigFix/idle.include\"" 'test:a test that ran nothing:[ -n "" ] && :' ; do
	rigWhy="${rigCase%%:*}" rigCase="${rigCase#*:}"
	rigRed="$( rigFixRun "" "${rigCase#*:}" )"
	rigAssert "${rigCase%%:*} raises the lines percent and is named $rigWhy" "$( rigField "$rigRed" unrelated-lines )/$( [[ "$rigRed" == *" main.sh:4 $rigWhy"* ]] && echo named )" "1/named"
done
rigRed="$( rigFixRun "" "$( printf 'case b in\n\ta) : ;;\n\tb) : ;;\nesac' )" )"
rigAssert "a case arm above the one taken raises the lines percent and is named arm" "$( rigField "$rigRed" unrelated-lines )/$( [[ "$rigRed" == *" main.sh:5 arm"* ]] && echo named )" "1/named"

if [ "$rigFails" -ne 0 ] ; then echo "⛔ CALL-PATH ISOLATION CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1 ; fi
echo "CALL_PATH_ISOLATION: OK ($rigPasses assertions, offline, one traced call)"
