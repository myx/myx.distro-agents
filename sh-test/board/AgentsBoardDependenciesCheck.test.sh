#!/usr/bin/env bash
## Behavioural check on the mechanical dependency recompute (sh-lib/board/AgentsTools.BoardDependencies.decl.include), which the main loop runs by script.
## Held, against a rig board with its own git repository:
##   1. a gate recorded at one end gets its other end as `blocked-by`: `blocks` on one item gives the other `blocked-by`; `blocks` is never written; a
##      name already there is not added twice; the list is kept, the new name after it
##   2. an item of processed, archived or retained is history and is never written, whichever end of the edge it is
##   3. a cycle of `blocks` is found and reported; what must happen first, what waits and on what, what is blocked with no blocker on the board, and
##      the number of independent items are reported (.local/agents/board-dependencies.last)
##   4. nothing is done while the board has not changed: a second call prints nothing and leaves the report as it was; an item written, one that
##      came or moved makes the next call recompute
##   5. the scan section is the report, or one line that there is none yet
##   6. a wave item of pending or blocked whose body names `Tracking document: <epic>, feature <id>`, where that epic's `## Done` holds the id, goes to
##      review with a Decisions line naming the Done line; one whose feature is open, or with no such line, stays; a moved item put back stays
## Offline: a temp data root with a local git repository, no remote; every call through one `env -i` whose child refuses to run outside this rig's tree.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigInclude="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.BoardDependencies.decl.include"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] && [ -f "$rigInclude" ] || rigRefuse "dispatcher or include not found"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsBoardDependenciesCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigData="$rigTmp/data"
mkdir -p "$rigTmp/ws/.local/agents" "$rigData"
rigGit(){ env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="/usr/bin:/bin" GIT_CONFIG_NOSYSTEM=1 git -C "$rigData" "$@" ; }
rigGit init -q || rigRefuse "git init failed"
rigGit config user.email rig@example.invalid
rigGit config user.name rig
rigGit config commit.gpgsign false

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigItem(){ ## state, bare name, extra frontmatter lines -- written and committed
	printf -- '---\ntype: task\nowner: rig\n%s---\n\nrig item\n' "$3" | rigOwnerBoardPut "$1" "$2.md"
	rigGit add -- "board/$1/$2.md" && rigGit commit -q -m "rig: $2" -- "board/$1/$2.md"
}
rigField(){ ## bare name, field -- its value, wherever the item lies
	local fieldState
	for fieldState in "$rigData"/board/*/ ; do
		[ -f "${fieldState}$1.md" ] || continue
		LC_ALL=C sed -n "s/^$2: //p" "${fieldState}$1.md" | head -1
		return 0
	done
}
## The one way this rig runs the function: a clean environment, the real dispatcher behind DistroAgentsTools.
rigRun(){ ## result file, function and arguments...
	local runOut="$1" ; shift
	env -i MDAT_TEAM_DATA_COMMIT_THREAD=off MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp" PATH="/usr/bin:/bin" GIT_CONFIG_NOSYSTEM=1 MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigData" MDLT_ORIGIN="$MDLT_ORIGIN" \
		MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" RIG_FN="$rigFn" RIG_INCLUDE="$rigInclude" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac
			DistroAgentsTools(){ ( cd "$MMDAPP" && bash "$RIG_FN" "$@" ) ; }
			. "$RIG_INCLUDE"
			"$@"
		' rig "$@" > "$runOut" 2>&1
	printf '%s' "$?" > "$runOut.rc"
}
rigReport="$rigTmp/ws/.local/agents/board-dependencies.last"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-owner-writes.include.sh" || exit 1
rigOwnerWs="$rigTmp/ws" rigOwnerData="$rigData" rigOwnerHome="$rigTmp/home" rigOwnerSkills="$rigTmp/skills"
rigOwnerBoardReady

echo "-- 5. before any recompute the section says so --"
rigRun "$rigTmp/s0" AgentsToolsBoardDependenciesSection
rigAssert "one line that there is none yet" "$( grep -c -F '(none recomputed yet)' "$rigTmp/s0" )" 1

echo "-- 1. the other end of a gate --"
rigItem running task-rig-a $'blocks: task-rig-b\n'
rigItem pending task-rig-b ''
rigItem backlog task-rig-d $'blocked-by: task-rig-c\n'
rigItem running task-rig-c ''
rigItem blocked task-rig-e $'blocked-by: task-rig-f\n'
rigItem running task-rig-f $'blocks: task-rig-e\n'
rigItem pending task-rig-g $'blocked-by: task-rig-h\n'
rigItem running task-rig-h $'blocks: task-rig-g, task-rig-i\n'
rigItem pending task-rig-i $'blocked-by: task-rig-h\n'
rigRun "$rigTmp/r1" AgentsToolsBoardDependencies
rigAssert "the call succeeds" "$( cat "$rigTmp/r1.rc" )" 0
rigAssert "a blocks at one end gives the other end its blocked-by" "$( rigField task-rig-b blocked-by )" "task-rig-a"
rigAssert "a blocked-by at one end writes no blocks at the other: the gating item has none, the gated keeps its blocked-by" "$( rigField task-rig-c blocks ):$( rigField task-rig-d blocked-by )" ":task-rig-c"
rigAssert "an edge recorded at both ends is left as it is: no line of it, nothing added twice" "$( rigField task-rig-e blocked-by ):$( rigField task-rig-f blocks ):$( grep -c -e 'task-rig-e' -e 'task-rig-f' "$rigTmp/r1" || : )" "task-rig-f:task-rig-e:0"
rigAssert "the new name is added after the list that stood there" "$( rigField task-rig-g blocked-by ):$( rigField task-rig-h blocks )" "task-rig-h:task-rig-g, task-rig-i"
rigAssert "each fix is said in one line, and only a blocked-by is ever a fix" "$( grep -c '^dependencies: ' "$rigTmp/r1" ):$( grep -c '^dependencies: .* has blocks ' "$rigTmp/r1" || : )" "1:0"
rigAssert "the item is written in its own state, and the store is committed" "$( rigGit status --porcelain | wc -l | LC_ALL=C tr -d ' ' ):$( [ -f "$rigData/board/pending/task-rig-b.md" ] && printf pending )" "0:pending"

echo "-- 2. history is never written --"
rigItem processed task-rig-p $'blocked-by: task-rig-q\n'
rigItem running task-rig-q $'blocks: task-rig-p, task-rig-r\n'
rigItem archived task-rig-r ''
rigRun "$rigTmp/r2" AgentsToolsBoardDependencies
rigAssert "an item of processed or archived is not touched, whichever end it is" "$( rigField task-rig-p blocked-by ):$( rigField task-rig-r blocked-by ):$( rigField task-rig-q blocks )" "task-rig-q::task-rig-p, task-rig-r"
rigItem processed task-rig-s $'blocks: task-rig-t\n'
rigItem pending task-rig-t ''
rigRun "$rigTmp/r2b" AgentsToolsBoardDependencies
rigAssert "an active item whose other end is history is not written either" "$( rigField task-rig-t blocked-by ):$( grep -c '^dependencies: ' "$rigTmp/r2b" || : )" ":0"

echo "-- 3. the report --"
rigItem running task-rig-x $'blocks: task-rig-y\n'
rigItem running task-rig-y $'blocks: task-rig-x\n'
rigItem blocked task-rig-z $'blocked-by: task-rig-gone\n'
rigItem backlog task-rig-solo ''
rigItem blocked task-rig-lone ''
rigRun "$rigTmp/r3" AgentsToolsBoardDependencies
rigAssert "a cycle of blocks is reported" "$( grep -c -E '^cycles: .*(task-rig-x -> task-rig-y -> task-rig-x|task-rig-y -> task-rig-x -> task-rig-y)' "$rigReport" )" 1
rigAssert "what must happen first: an item that gates others and waits for none" "$( sed -n 's/^must happen first: //p' "$rigReport" | LC_ALL=C tr ' ' '\n' | grep -c -x -e task-rig-a -e task-rig-c -e task-rig-f -e task-rig-h -e task-rig-q )" 5
rigAssert "what waits, and on what" "$( grep -c -x -e '- task-rig-b <- task-rig-a' -e '- task-rig-d <- task-rig-c' -e '- task-rig-i <- task-rig-h' "$rigReport" )" 3
rigAssert "a blocked item naming no blocker on the board" "$( sed -n 's/^blocked with no blocker on the board: //p' "$rigReport" )" "task-rig-z"
rigAssert "a blocked item with no recorded edge at all is reported as such, and not counted independent" "$( sed -n 's/^blocked with no recorded edge: //p' "$rigReport" )" "task-rig-lone"
rigAssert "the independent items are counted" "$( sed -n 's/^independent: //p' "$rigReport" )" 2
rigAssert "the fixes of the first recompute stay in the report that made them" "$( grep -c -x -F -e '- task-rig-b blocked-by now task-rig-a' "$rigReport" || : )" 0
rigRun "$rigTmp/s1" AgentsToolsBoardDependenciesSection
rigAssert "the section is the report" "$( grep -c -F '## board dependencies (recomputed ' "$rigTmp/s1" )" 1

echo "-- 4. nothing while the board has not changed --"
rigSumBefore="$( cksum < "$rigReport" )"
rigRun "$rigTmp/r4" AgentsToolsBoardDependencies
rigAssert "a call with no change prints nothing and leaves the report as it was" "$( wc -c < "$rigTmp/r4" | LC_ALL=C tr -d ' ' ):$( [ "$( cksum < "$rigReport" )" = "$rigSumBefore" ] && printf same )" "0:same"
sleep 1
printf -- '---\ntype: task\nowner: rig\nblocks: task-rig-solo\n---\n\nrig item\n' | rigOwnerBoardPut running task-rig-new.md
rigGit add -- board/running/task-rig-new.md && rigGit commit -q -m "rig: new"
rigRun "$rigTmp/r5" AgentsToolsBoardDependencies
rigAssert "an item that came makes the next call recompute" "$( rigField task-rig-solo blocked-by ):$( grep -c '^dependencies: task-rig-solo' "$rigTmp/r5" )" "task-rig-new:1"
rigAssert "and the report names what it wrote this time" "$( grep -c -x -F -e '- task-rig-solo blocked-by now task-rig-new' "$rigReport" )" 1
sleep 1
rigGit mv board/running/task-rig-new.md board/review/task-rig-new.md && rigGit commit -q -m "rig: moved"
rigRun "$rigTmp/r6" AgentsToolsBoardDependencies
rigAssert "an item that moved makes it recompute too, and nothing is left to write" "$( wc -c < "$rigTmp/r6" | LC_ALL=C tr -d ' ' ):$( grep -c 'task-rig-new' "$rigReport" | awk '{ print ( $1 > 0 ) ? "named" : "none" ; }' )" "0:named"

echo "-- 6. a wave item whose feature reads done in its epic goes to review, whatever wrote the Done --"
printf '# rig epic\n\n## S1 - one\n\n1. item one\n2. item two\n\n## S3 - three\n\n## Done\n\n- S1.2: the second item holds now.\n- S3: the third feature holds now.\n' \
	| rigOwnerVaultPut epic-blueprint-20261101T0000Z-rigwave.md
rigGit add -A && rigGit commit -q -m "rig: epic"
rigWave(){ ## state, bare name, feature id -- a wave item as the epic-wave routine writes it, its feature named in its body
	printf -- '---\ntype: task\nowner: rig\n---\n\n# Task: build %s\n\n- Routine: magic-team.epic-build.routine\n- Tracking document: epic-blueprint-20261101T0000Z-rigwave, feature %s\n- Executor: rig\n\n## Decisions\n\n' "$3" "$3" \
		| rigOwnerBoardPut "$1" "$2.md"
	rigGit add -- "board/$1/$2.md" && rigGit commit -q -m "rig: $2" -- "board/$1/$2.md"
}
rigWave pending task-rig-wave-item S1.2
rigWave blocked task-rig-wave-feature S3
rigWave pending task-rig-wave-open S1.1
rigItem pending task-rig-wave-none ''
rigRun "$rigTmp/r7" AgentsToolsBoardDependencies
rigWhere(){ ## bare name -- the state the item lies in
	local whereState
	for whereState in "$rigData"/board/*/ ; do [ ! -f "${whereState}$1.md" ] || { whereState="${whereState%/}" ; printf '%s' "${whereState##*/}" ; return 0 ; } ; done
}
rigAssert "an item and a feature that read done move to review, from pending and from blocked" "$( rigWhere task-rig-wave-item ):$( rigWhere task-rig-wave-feature )" "review:review"
rigAssert "control: a wave item whose feature is not done, and an item with no tracking line, stay where they are" "$( rigWhere task-rig-wave-open ):$( rigWhere task-rig-wave-none )" "pending:pending"
rigAssert "the moved item's Decisions name the Done line, for its reviewer to accept" \
	"$( grep -c -F 'feature S1.2 reads done in epic-blueprint-20261101T0000Z-rigwave: - S1.2: the second item holds now.' "$rigData/board/review/task-rig-wave-item.md" 2> /dev/null || : )" 1
rigAssert "each move is said in one line" "$( grep -c '^done features: ' "$rigTmp/r7" || : )" 2
rigRun "$rigTmp/r8" AgentsToolsBoardDependencies
rigAssert "the next call finds nothing more to move" "$( grep -c '^done features: ' "$rigTmp/r8" || : )" 0
## put back to pending by its reviewer: the pass that already moved it for that Done line leaves it there
rigOwnerBoardMove review pending task-rig-wave-item.md
rigRun "$rigTmp/r9" AgentsToolsBoardDependencies
rigAssert "an item put back after the pass moved it is left alone" "$( rigWhere task-rig-wave-item ):$( grep -c '^done features: ' "$rigTmp/r9" || : )" "pending:0"

echo "-- 7. an item's effective priority is its own score plus the score of every item it gates, each once --"
rigItem running task-rig-pa $'rice-profit: 0.60\nrice-cost: 0.10\nrice-time: 0.10\nrice-dependencies: 0.10\n'
rigItem pending task-rig-pb $'blocked-by: task-rig-pa\nrice-profit: 0.30\nrice-cost: 0.10\nrice-time: 0.10\nrice-dependencies: 0.10\n'
rigItem backlog task-rig-pc $'blocked-by: task-rig-pb, task-rig-pa\nrice-profit: 0.90\nrice-cost: 0.10\nrice-time: 0.10\nrice-dependencies: 0.10\n'
rigItem pending task-rig-pd $'blocked-by: task-rig-pa\n'
rigItem running task-rig-pe ''
rigItem pending task-rig-pf $'blocked-by: task-rig-pe\nrice-profit: 0.90\nrice-cost: 0.10\nrice-time: 0.10\nrice-dependencies: 0.10\n'
rigRun "$rigTmp/r10" AgentsToolsBoardDependencies
rigAssert "the whole chain counts, and an item reached by two edges counts once" "$( grep -c -x -F -e '- task-rig-pa: 6.00 (own 2.00, gates 3)' "$rigReport" )" 1
rigAssert "an item in the middle carries what lies behind it" "$( grep -c -x -F -e '- task-rig-pb: 4.00 (own 1.00, gates 1)' "$rigReport" )" 1
rigAssert "an item with no score of its own still carries what it gates" "$( grep -c -x -F -e '- task-rig-pe: 3.00 (own none, gates 1)' "$rigReport" )" 1
rigAssert "control: an item that gates nothing, and one that gates only unscored items, get no row" "$( grep -c -e '^- task-rig-pc: ' -e '^- task-rig-h: ' "$rigReport" || : )" 0
rigAssert "the same values are kept as rows for the start order" "$( LC_ALL=C sort "$rigTmp/ws/.local/agents/board-dependencies.priority" | tr '\t\n' ':,' )" "task-rig-pa:6.00,task-rig-pb:4.00,task-rig-pe:3.00,"
rigAssert "the rows stand highest first" "$( awk '/^- task-rig-p[abe]: / { printf "%s ", substr( $2, 10, 2 ) ; }' "$rigReport" )" "pa pb pe "

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ BOARD DEPENDENCIES CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'BOARD_DEPENDENCIES: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
