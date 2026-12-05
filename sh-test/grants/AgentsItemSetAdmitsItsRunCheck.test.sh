#!/usr/bin/env bash
## Behavioural check: the set the tracked item itself carries admits the run that tracks it
## (AgentsToolsPermissionItemRunsScan, AgentsTools.PermissionHolds.include), whether that run is
## one of several in a coworking session or alone in its own session, which the arm before it
## never reached: AgentsToolsGrantsItemRuns reads only records sharing the run's own coworking
## session, so a lone run found no store and no arm answered.
## Proved through the apply gate's own call: `--apply-tool plan` and `--apply-tool apply` for a
## live path in the item's approved set, its row written in the place form a member's entry
## takes, and the grant read that names it.
## Held:
##   1. The item carries no set: the gate refuses, prints its one REFUSAL-ID, puts nothing in place.
##   2. The same item carrying the set: the plan and the apply accept, and the files land.
##   3. The grant read names it `planned <item>`.
##   4. The set is the item's own: another member of that session is refused.
##   5. The item closed, the set admits nothing again: refused, with its REFUSAL-ID.
## Red recipe: restore the arm's early `return 1` where the item's own run stores are none, and
## section 2 fails on the refused plan and apply.
## Offline: HOME, the workspace, the board and the repository are this rig's own temp tree,
## guarded on every call. Never the live team data or .local/agents.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigFn="$rigPackage/sh-scripts/DistroAgentsTesting.fn.sh"
rigTools="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigFn" ] || rigRefuse "the tooling is not at the origin this workspace resolves: $rigFn"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsItemSetAdmitsItsRunCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigHome="$rigTmp/home"
## The reader of the diff, stubbed as AgentsApplyToolCheck does: it passes every diff, and each apply here is read by it first.
rigStub="$rigTmp/reviewer.sh"
printf 'cat "$0.reply" || exit 3\n' > "$rigStub" && printf 'VERDICT: PASS\n' > "$rigStub.reply" || exit 1
rigWs="$rigTmp/ws"
rigRepo="$rigTmp/repo"
rigData="$rigTmp/data"
rigScratch="$rigTmp/scratch"
rigLiveD="$rigRepo/source/myx/p/d"
rigMineD="$rigScratch/source/myx/p/d"
rigBaseD="$rigScratch/base/myx/p/d"
mkdir -p "$rigHome" "$rigWs/.local/agents" "$rigWs/.local/temp" "$rigWs/source/rig/rig-proj" "$rigTmp/bin"
## The rig workspace holds a project declaring one place over the repository, so an item's row can
## name its target in the place form a member's own entry takes.
printf 'Name: rig\n' > "$rigWs/source/rig/repository.inf"
printf 'Name: rig-proj\n\nDeclares: \\\n\tmagic-team:directory:rig-live:ceiling-write:%s:*\n\n' "$rigRepo" > "$rigWs/source/rig/rig-proj/project.inf"
for rigMember in magic-developer magic-coordinator magic-tester ; do
	mkdir -p "$rigWs/.local/agents/members/$rigMember"
	printf -- '---\nname: %s\ndescription: rig member\n---\n' "$rigMember" > "$rigWs/.local/agents/members/$rigMember/SKILL.md"
	printf 'rig\n' > "$rigWs/.local/agents/members/$rigMember/$rigMember.basic.md"
done
rigHost="$( hostname -s 2> /dev/null )" || rigHost="unknown"
rigActor="magic-developer"
rigSession="rig-solo"
rigTask="task-20261130T0000Z-rig-item-set"
rigDispatch="dispatch-20261130T0000Z-rig-item-set-run"
rigSetRow="participants:allow-write:rig-live:source/myx/p/**:human-owner:20261130T0000Z"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One run of the apply tool in the rig, its own bash, the acting member's session given and the
## caller's session variables kept out of it. Output and rc captured.
rigOp(){ ## result file, the operation's verb and arguments...
	local res="$1" ; shift
	[ "$1" != apply ] || rigOp "$res.review" review "${@:2}"
	env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID \
		HOME="$rigHome" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SPAWN_AGENT="$rigActor" MDAT_SESSION_ID="$rigSession" MDAT_APPLY_REVIEW_STUB="$rigStub" \
		bash -c '. "$1" ; shift ; DistroAgentsTesting --apply-tool "$@"' _ "$rigFn" "$@" > "$res" 2>&1
	printf '%s' "$?" > "$res.rc"
}
## One call of the tooling in the rig, as the same run: its output and rc captured.
rigCall(){ ## result file, arguments...
	local res="$1" ; shift
	env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID \
		HOME="$rigHome" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SPAWN_AGENT="$rigActor" MDAT_SESSION_ID="$rigSession" \
		bash "$rigTools" "$@" > "$res" 2>&1
	printf '%s' "$?" > "$res.rc"
}
rigItemWrite(){ ## the item's front matter after its type and owner
	rigOwnerBoardWrite running "$rigTask.md" -- '---\ntype: task\nowner: magic-developer\n%s---\n\n# rig task, one item set\n' "$1"
	[ -f "$rigData/board/running/$rigTask.md" ] || rigRefuse "the rig's task item could not be written"
}
## The run alone in its own session, on a dispatch item that tracks the task. Its record is the
## spawn store's own, so the item link is the one the gate reads.
rigSpawned="$rigWs/.local/agents/spawned"
mkdir -p "$rigSpawned/trk-$rigSession"
printf -- '---\nsession-id: %s\nspawn-id: %s\nparent-spawn-id: none\ntracking-name: trk-%s\nhost: %s\nowner: %s\nstatus: spawn-started\nspawns: %s\n---\n\n# rig run\n' \
	"$rigSession" "$rigSession" "$rigSession" "$rigHost" "$rigActor" "$rigDispatch" | rigOwnerWs="$rigWs" rigOwnerSpawnPut "$rigSession" \
	|| rigRefuse "the run's record could not be written"
rigOwnerBoardWrite running "$rigDispatch.md" -- '---\ntype: dispatch\nowner: magic-developer\nsession-id: %s\ntracks: %s\n---\n\n# rig dispatch\n' \
	"$rigSession" "$rigTask"
[ -f "$rigData/board/running/$rigDispatch.md" ] || rigRefuse "the rig's dispatch item could not be written"
## The one file this work changes, at its base and with this work's text, and the two lists.
rigFresh(){
	rm -rf "$rigRepo" "$rigScratch"
	mkdir -p "$rigLiveD" "$rigBaseD" "$rigMineD"
	printf 'one\ntwo\nthree\n' > "$rigLiveD/a.sh"
	cp -p "$rigLiveD/a.sh" "$rigBaseD/a.sh"
	sed 's/^two$/two MINE/' "$rigLiveD/a.sh" > "$rigMineD/a.sh"
	printf 'myx/p/d/a.sh\n' > "$rigScratch/changed-files.txt"
	cp -p "$rigScratch/changed-files.txt" "$rigScratch/apply-order.txt"
	printf 'myx/p\n' > "$rigScratch/packages.txt"
}
rigRefusalIds(){ ## result file -- how many REFUSAL-ID lines it holds
	LC_ALL=C grep -c -E '^REFUSAL-ID: refusal-[0-9a-f-]+$' "$1" 2> /dev/null || :
}
rigPlaceRegistered(){
	env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID \
		HOME="$rigHome" MMDAPP="$rigWs" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$rigTools" --intern-directory-register > "$rigTmp/register.out" 2>&1 \
		|| rigRefuse "the rig's place could not be registered: $( head -3 "$rigTmp/register.out" )"
}

rigPlaceRegistered

## ---------------------------------------------------------------- 1. the item carries no set
echo "-- 1. the item carries no set: the gate refuses, names its refusal, and nothing lands --"
rigItemWrite ''
rigFresh ; rigOp "$rigTmp/no-set.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "the lone run is refused, naming the member and the path" \
	"$( LC_ALL=C grep -c -F "GRANT REFUSED: $rigLiveD/a.sh -- $rigActor holds no grant for it" "$rigTmp/no-set.out" )" 1
rigAssert "and its one REFUSAL-ID is printed under it" "$( rigRefusalIds "$rigTmp/no-set.out" )" 1
rigAssert "nothing is put in place, and the apply ends not-ready" "$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" ):$( cat "$rigTmp/no-set.out.rc" )" 0:4

## ---------------------------------------------------------------- 2. the item carries the set
echo "-- 2. the same item carrying the set: the lone run's plan and apply are accepted --"
rigItemWrite "access-control: $rigSetRow"$'\n'
rigFresh ; rigOp "$rigTmp/plan.out" plan --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "the plan names the file at its base, and refuses nothing" \
	"$( LC_ALL=C grep -c 'at base: myx/p/d/a.sh' "$rigTmp/plan.out" ):$( LC_ALL=C grep -c 'GRANT REFUSED' "$rigTmp/plan.out" ):$( cat "$rigTmp/plan.out.rc" )" 1:0:0
rigOp "$rigTmp/apply.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "the apply puts it in place and reads it back" \
	"$( LC_ALL=C grep -c 'two MINE' "$rigLiveD/a.sh" ):$( LC_ALL=C grep -c -x -F "read-back: $rigLiveD/a.sh, cmp clean against the staged file" "$rigTmp/apply.out" ):$( cat "$rigTmp/apply.out.rc" )" 1:1:0
rigAssert "and no refusal is printed on it" "$( LC_ALL=C grep -c 'GRANT REFUSED' "$rigTmp/apply.out" )" 0

## ---------------------------------------------------------------- 3. the grant it answered with
echo "-- 3. the grant read names the item's own set --"
rigCall "$rigTmp/read.out" --intern-op-permission-grant-read "$rigActor" --session-id "$rigSession" --tool Write --target "$rigLiveD/a.sh"
rigAssert "the item's set is what admits the call" "$( LC_ALL=C grep -c -x "GRANT: planned $rigTask.md" "$rigTmp/read.out" )" 1
rigCall "$rigTmp/holds.out" --intern-op-permission-holds "$rigActor" Write "$rigLiveD/a.sh" --session-id "$rigSession"
rigAssert "and the member holds it through that set" "$( LC_ALL=C grep -c -x "HOLDS granted planned $rigTask.md" "$rigTmp/holds.out" )" 1
rigCall "$rigTmp/outside.out" --intern-op-permission-grant-read "$rigActor" --session-id "$rigSession" --tool Write --target "$rigRepo/ELSE/x.txt"
rigAssert "a path outside the set is still no grant" "$( LC_ALL=C grep -c '^GRANT:' "$rigTmp/outside.out" )" 0

## ---------------------------------------------------------------- 4. the item's set is the item's
echo "-- 4. the set is for the item's members: another member of that session is refused --"
rigFresh ; rigActor="magic-tester" rigOp "$rigTmp/other.out" apply --repository "$rigRepo" --scratch "$rigScratch" ; rigActor="magic-developer"
rigAssert "another member's call is refused, with its REFUSAL-ID" \
	"$( LC_ALL=C grep -c -F 'GRANT REFUSED' "$rigTmp/other.out" ):$( rigRefusalIds "$rigTmp/other.out" )" 1:1
rigAssert "and nothing of its work is put in place" "$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" )" 0

## ---------------------------------------------------------------- 5. for as long as the item is open
echo "-- 5. the item closed, the set admits nothing again --"
rigOwnerBoardReady || rigRefuse "the board could not be made ready to be written"
mv "$rigData/board/running/$rigTask.md" "$rigData/board/processed/$rigTask.md"
rigFresh ; rigOp "$rigTmp/closed.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "refused again, and one REFUSAL-ID printed" "$( LC_ALL=C grep -c -F 'GRANT REFUSED' "$rigTmp/closed.out" ):$( rigRefusalIds "$rigTmp/closed.out" )" 1:1
rigAssert "the live file is left as it stood" "$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" ):$( cat "$rigTmp/closed.out.rc" )" 0:4
mv "$rigData/board/processed/$rigTask.md" "$rigData/board/running/$rigTask.md"
rigAssert "control: the item open again, the same call lands" "$( rigFresh ; rigOp "$rigTmp/reopen.out" apply --repository "$rigRepo" --scratch "$rigScratch" ; LC_ALL=C grep -c 'two MINE' "$rigLiveD/a.sh" )" 1

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ITEM SET ADMITS ITS RUN CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'ITEM_SET_ADMITS_ITS_RUN: OK (%d assertions, offline, throwaway rig)\n' "$rigPassCount"
