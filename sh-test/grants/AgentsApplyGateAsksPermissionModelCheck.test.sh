#!/usr/bin/env bash
## Behavioural check on the apply tool's grant gate (DistroAgentsTestingApplyGrantRefused,
## sh-lib/schedule/AgentsTools.ApplyTool.include): the gate asks the permission model's own question,
## AgentsToolsPermissionHolds, as every other gate does. A write the model holds is a write the apply
## accepts, and a write the model refuses is refused here, with one REFUSAL-ID and a route that answers.
## Proved through the real tool, `--apply-tool plan`, with the model's own operation beside it:
##   1. the floor, a standing row, a session grant and a task grant: the model holds the write, and the
##      plan of a file there is accepted;
##   2. a path no layer grants, and a path a deny row takes away: the model refuses it, and so does the
##      plan, printing one GRANT REFUSED and one REFUSAL-ID;
##   3. that refusal's route answers: it names who can grant the write, and never reports that the
##      member holds it already.
## Red recipe: give the gate its own narrower scan again, session and task grants only, and section 1
## fails on the floor and on the standing row.
## Offline: HOME, the workspace, the board and the repository are this rig's own tree, guarded on every
## call. A fake curl first on PATH logs each Slack call and opens no socket.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigFn="$rigPackage/sh-scripts/DistroAgentsTesting.fn.sh"
rigTools="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigFn" ] || rigRefuse "the tooling is not at the origin this workspace resolves: $rigFn"
[ -f "$rigTools" ] || rigRefuse "the tools entry is not there: $rigTools"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsApplyGateAsksPermissionModelCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigHome="$rigTmp/home"
rigWs="$rigTmp/ws"
rigData="$rigTmp/data"
rigScratch="$rigTmp/scratch"
rigMember="keeper-myx"
rigPasser="magic-coordinator"
rigSession="rig-cow"
rigRunId="rig-run-1"
rigTask="task-20261208T0300Z-rig-apply-gate"
mkdir -p "$rigHome" "$rigTmp/bin" "$rigWs/.local/agents/pending" "$rigWs/.local/agents/sessions" \
	"$rigWs/source/rig/rig-proj" "$rigScratch/base/myx/p/d" "$rigScratch/source/myx/p/d"
for rigName in "$rigMember" "$rigPasser" ; do
	mkdir -p "$rigWs/.local/agents/members/$rigName"
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigName" > "$rigWs/.local/agents/members/$rigName/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigName/$rigName.basic.md"
done
## The fake curl: a refusal's route and its set ask reach Slack, and this rig opens no socket.
cp "$rigPackage/sh-test/check-fixtures/slack-send-identity-check.curl.stub.sh" "$rigTmp/bin/curl" || rigRefuse "the fake curl fixture is missing from the package"
chmod +x "$rigTmp/bin/curl"
printf 'SLACK_CHANNEL_HUMAN_OWNER=URIGOWNER1\nSLACK_BOT_TOKEN=rig-bot-token\nSLACK_CHANNEL_MAGIC_TEAM=CRIG00001\n' > "$rigWs/.local/agents/magic-team.agent.env"
## One standing write row for the member, one for the coordinator that passes a grant on.
printf '%s:ws:workspace:Edit(%s/STANDROW/**)\n%s:ws:workspace:Edit(%s/SESSGR/**)\n' \
	"$rigMember" "$rigWs" "$rigPasser" "$rigWs" > "$rigWs/.local/agents/permissions.registry"
## A deny row over DENIED/**, through the declares of a project of the rig's own namespace.
printf 'Name: rig\n' > "$rigWs/source/rig/repository.inf"
printf 'Name: rig-proj\n\nDeclares: \\\n\tmagic-team:permissions:workspace:*:deny-write:%s:%s/DENIED/**\n' "$rigMember" "$rigWs" > "$rigWs/source/rig/rig-proj/project.inf"
for rigFolder in STANDROW SESSGR TASKGR NONE DENIED ; do
	mkdir -p "$rigWs/$rigFolder/repo/source/myx/p/d"
	printf 'one\ntwo\nthree\n' > "$rigWs/$rigFolder/repo/source/myx/p/d/a.sh"
done
## The floor's own folder: `.local/temp/**` holds for every member of the workspace it sits in.
mkdir -p "$rigWs/.local/temp/FLOOR/repo/source/myx/p/d"
printf 'one\ntwo\nthree\n' > "$rigWs/.local/temp/FLOOR/repo/source/myx/p/d/a.sh"
## This work's file, at its base and with its text, and the three lists an apply reads.
printf 'one\ntwo\nthree\n' > "$rigScratch/base/myx/p/d/a.sh"
printf 'one\nMINE\nthree\n' > "$rigScratch/source/myx/p/d/a.sh"
printf 'myx/p/d/a.sh\n' > "$rigScratch/changed-files.txt"
cp -p "$rigScratch/changed-files.txt" "$rigScratch/apply-order.txt"
printf 'myx/p\n' > "$rigScratch/packages.txt"
## The run: the member's own, beside the coordinator's, both in the one coworking session.
rigSpawned="$rigWs/.local/agents/spawned"
rigHost="$( hostname -s 2> /dev/null )" || rigHost="unknown"
mkdir -p "$rigSpawned/trk-$rigRunId" "$rigSpawned/trk-rig-coord"
printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\ntracking-name: trk-%s\nhost: %s\nowner: %s\nstatus: spawn-started\n---\n\n# rig run\n' \
	"$rigSession" "$rigRunId" "$rigRunId" "$rigHost" "$rigMember" | rigOwnerWs="$rigWs" rigOwnerSpawnPut "$rigRunId" \
	|| rigRefuse "the run's record could not be written"
printf -- '---\nsession-id: %s\nspawn-id: rig-coord\nparent-spawn-id: none\ntracking-name: trk-rig-coord\nhost: %s\nowner: %s\nstatus: spawn-started\n---\n\n# rig coordinator\n' \
	"$rigSession" "$rigHost" "$rigPasser" | rigOwnerWs="$rigWs" rigOwnerSpawnPut rig-coord \
	|| rigRefuse "the coordinator's record could not be written"
rigOwnerBoardWrite running "$rigTask.md" -- '---\ntype: task\nowner: %s\n---\n\n# rig task, the apply gate\n' "$rigMember" \
	|| rigRefuse "the rig's task item could not be written"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One call in the rig, as one member's run, the fake curl first on PATH: output into <result>, rc beside it.
## The ambient environment is kept, as the sibling checks keep it: the tooling's distro door reads its
## own install's bin off PATH, and an emptied PATH would fail the model rather than measure it.
rigCall(){ ## result file, member, session, command...
	local callRes="$1" callMember="$2" callSession="$3" ; shift 3
	env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u harnessSessionId -u harnessAgent \
		HOME="$rigHome" PATH="$rigTmp/bin:$PATH" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" \
		MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SPAWN_AGENT="$callMember" \
		MDAT_SESSION_ID="$callSession" MDAT_WORKSPACE_MODE=team-rig RIG_TMP="$rigTmp" \
		RIG_CURL_LOG="$rigTmp/calls" RIG_SCENARIO="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; cd "$MMDAPP" && exec "$@"' rig "$@" > "$callRes" 2>&1
	printf '%s' "$?" > "$callRes.rc"
}
## The permission model's own answer about one path, as its operation prints it.
rigHolds(){ ## folder -- HOLDS <layer>, or NOT-HOLDS
	rigCall "$rigTmp/holds-$1.out" "$rigMember" "$rigRunId" \
		bash "$rigTools" --intern-op-permission-holds "$rigMember" Write "$rigWs/$1/repo/source/myx/p/d/a.sh" --session-id "$rigRunId"
	LC_ALL=C grep -E '^(HOLDS|NOT-HOLDS)' "$rigTmp/holds-$1.out" 2> /dev/null | head -1
}
## The apply tool's plan of the same path.
rigPlan(){ ## result stem, folder
	rigCall "$1.out" "$rigMember" "$rigRunId" \
		bash -c '. "$1" ; shift ; DistroAgentsTesting --apply-tool "$@"' rig "$rigFn" \
		plan --repository "$rigWs/$2/repo" --scratch "$rigScratch"
}
rigRefusalIdCount(){ ## result file
	LC_ALL=C grep -c -E '^REFUSAL-ID: refusal-[0-9a-f-]+$' "$1" 2> /dev/null || :
}

## ---------------------------------------------------------------- the grants the model holds
echo "-- 1. the floor, a standing row, a session grant and a task grant: held, and the plan accepts --"
## The session grant: the coordinator passes a write of its own standing row on.
rigCall "$rigTmp/pass.out" "$rigPasser" rig-coord \
	bash "$rigTools" --pass-permission --team-member "$rigPasser" --to "$rigMember" --tool Write --target "$rigWs/SESSGR/**" --kind session --session-id "$rigSession"
rigPassLine="$( LC_ALL=C grep -E '^GRANT: session ' "$rigTmp/pass.out" 2> /dev/null | head -1 )"
[ -n "$rigPassLine" ] || { cat "$rigTmp/pass.out" >&2 ; rigRefuse "the rig's session grant was not passed" ; }
## The task grant: the item's own permission set, applied.
printf 'scope: task\nitem: %s\nsession-id: %s\nparticipants: %s\nentry: Write:%s/TASKGR/**\n' \
	"$rigTask" "$rigRunId" "$rigMember" "$rigWs" > "$rigWs/.local/agents/pending/set-ask-rig.set"
rigCall "$rigTmp/set.out" "$rigMember" "$rigRunId" \
	bash -c 'MDSC_CMD=rig ; . "$1" ; AgentsToolsPermissionSetApply "$2" human-owner' rig \
	"$rigPackage/sh-lib/grants/AgentsTools.InternOpPermission.include" set-ask-rig
[ "$( LC_ALL=C grep -c -E '^GRANT: set ' "$rigTmp/set.out" 2> /dev/null || : )" = 1 ] || { cat "$rigTmp/set.out" >&2 ; rigRefuse "the rig's task grant was not applied" ; }
## The floor's folder sits in the workspace's own temp, so its path is read from there.
rigHoldsFloor(){ rigCall "$rigTmp/holds-floor.out" "$rigMember" "$rigRunId" \
	bash "$rigTools" --intern-op-permission-holds "$rigMember" Write "$rigWs/.local/temp/FLOOR/repo/source/myx/p/d/a.sh" --session-id "$rigRunId"
	LC_ALL=C grep -E '^(HOLDS|NOT-HOLDS)' "$rigTmp/holds-floor.out" 2> /dev/null | head -1 ; }
rigPlanFloor(){ rigCall "$rigTmp/plan-floor.out" "$rigMember" "$rigRunId" \
	bash -c '. "$1" ; shift ; DistroAgentsTesting --apply-tool "$@"' rig "$rigFn" \
	plan --repository "$rigWs/.local/temp/FLOOR/repo" --scratch "$rigScratch" ; }
rigAssert "the model holds the floor's write" "$( rigHoldsFloor )" "HOLDS floor"
rigPlanFloor
rigAssert "and the plan of that file is accepted" \
	"$( LC_ALL=C grep -c 'at base: myx/p/d/a.sh' "$rigTmp/plan-floor.out" ):$( LC_ALL=C grep -c 'GRANT REFUSED' "$rigTmp/plan-floor.out" )" "1:0"
rigAssert "the model holds the standing row's write" "$( rigHolds STANDROW )" "HOLDS standing"
rigPlan "$rigTmp/plan-standrow" STANDROW
rigAssert "and the plan of that file is accepted" \
	"$( LC_ALL=C grep -c 'at base: myx/p/d/a.sh' "$rigTmp/plan-standrow.out" ):$( LC_ALL=C grep -c 'GRANT REFUSED' "$rigTmp/plan-standrow.out" )" "1:0"
rigAssert "the model holds the session grant's write" "$( rigHolds SESSGR | cut -d' ' -f1,2 )" "HOLDS passed"
rigPlan "$rigTmp/plan-sessgr" SESSGR
rigAssert "and the plan of that file is accepted" \
	"$( LC_ALL=C grep -c 'at base: myx/p/d/a.sh' "$rigTmp/plan-sessgr.out" ):$( LC_ALL=C grep -c 'GRANT REFUSED' "$rigTmp/plan-sessgr.out" )" "1:0"
rigAssert "the model holds the task grant's write" "$( rigHolds TASKGR | cut -d' ' -f1,2 )" "HOLDS set"
rigPlan "$rigTmp/plan-taskgr" TASKGR
rigAssert "and the plan of that file is accepted" \
	"$( LC_ALL=C grep -c 'at base: myx/p/d/a.sh' "$rigTmp/plan-taskgr.out" ):$( LC_ALL=C grep -c 'GRANT REFUSED' "$rigTmp/plan-taskgr.out" )" "1:0"

## ---------------------------------------------------------------- the writes the model refuses
echo "-- 2. a path no layer grants, and one a deny row takes away: refused, with one REFUSAL-ID --"
rigAssert "the model refuses the ungranted write" "$( rigHolds NONE )" "NOT-HOLDS"
rigPlan "$rigTmp/plan-none" NONE
rigAssert "the plan refuses it, naming the member and the path" \
	"$( LC_ALL=C grep -c -F "GRANT REFUSED: $rigWs/NONE/repo/source/myx/p/d/a.sh -- $rigMember holds no grant for it" "$rigTmp/plan-none.out" )" 1
rigAssert "with its one REFUSAL-ID" "$( rigRefusalIdCount "$rigTmp/plan-none.out" )" 1
rigAssert "the model refuses the denied write" "$( rigHolds DENIED )" "NOT-HOLDS"
rigPlan "$rigTmp/plan-denied" DENIED
rigAssert "the plan refuses it, with its one REFUSAL-ID" \
	"$( LC_ALL=C grep -c -F 'GRANT REFUSED' "$rigTmp/plan-denied.out" ):$( rigRefusalIdCount "$rigTmp/plan-denied.out" )" "1:1"

## ---------------------------------------------------------------- the route of that refusal
echo "-- 3. the refusal's route answers: it names who can grant the write --"
rigNoneId="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigTmp/plan-none.out" | head -1 )"
[ -n "$rigNoneId" ] || rigRefuse "the refused plan printed no refusal id"
rigCall "$rigTmp/route.out" "$rigMember" "$rigRunId" \
	bash "$rigTools" --intern-op-permission-route "$rigMember" --session-id "$rigRunId" --refusal-id "$rigNoneId" --address-to "$rigPasser"
rigAssert "the route names a party the ask can reach" \
	"$( LC_ALL=C grep -c -E '^ROUTE: (human-owner|magic-coordinator)$' "$rigTmp/route.out" )" 1
rigAssert "and the member is never told it holds the write already" \
	"$( LC_ALL=C grep -c -i 'holds every entry already' "$rigTmp/route.out" )" 0

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ APPLY GATE ASKS PERMISSION MODEL CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'APPLY_GATE_ASKS_PERMISSION_MODEL: OK (%d assertions, offline, throwaway rig)\n' "$rigPassCount"
