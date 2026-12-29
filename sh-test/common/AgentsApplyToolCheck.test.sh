#!/usr/bin/env bash
## The apply tool (DistroAgentsTesting.fn.sh --apply-tool) against a throwaway rig: the four beats mark, level, plan and
## apply, and the faults the tool refuses. Each scenario runs the operation in its own bash, on a rig whose repository is
## OUTSIDE the workspace it runs in, one repository per call. Nothing touches a real tree; the lock lives under the rig.
## A file on live keeps its own mode through an apply: an executable one stays executable though its scratch copy lost the bit.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTesting.fn.sh"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigFn" ] || rigRefuse "the tool file is not there: $rigFn"
command -v diff3 > /dev/null 2>&1 || rigRefuse "diff3 is not on PATH"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsApplyToolCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## The rig: a builder workspace (the lock lives under its .local/temp), a repository OUTSIDE it, and this work's scratch.
rigWs="$rigTmp/ws"
rigRepo="$rigTmp/repo"
rigScratch="$rigTmp/scratch"
rigLiveD="$rigRepo/source/myx/p/d"
rigMineD="$rigScratch/source/myx/p/d"
rigBaseD="$rigScratch/base/myx/p/d"
## Every apply runs as this member and session, so a grant of whoever started the check never answers for the repository.
rigActor="magic-developer"
rigSession="rig-apply"
rigOpSession=""
rigTools="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
## The review routine's session, stubbed: it keeps the task file it is given beside itself and replies the file beside it (none = unreachable); every apply is passed unless rigAutoReview is no.
rigStub="$rigTmp/reviewer.sh"
printf '%s\n' 'tail -n 1 "${1%/*}/review.txt" > "$0.seen" 2> /dev/null ; cp "$1" "$0.task" && cat "$0.reply" || exit 3' > "$rigStub" && printf 'VERDICT: PASS\n' > "$rigStub.reply" || exit 1
rigAutoReview=yes

## One run in its own bash under set -e, as the executed tool runs, output and rc in files. A plan or apply first holds the rig session's grant of every listed live path.
rigOp(){ ## result file, the operation's verb and arguments...
	local opResult="$1" opVerb="$2" opListed opRefusal
	shift 2
	case "$opVerb" in
		plan|apply)
			## A grant covers its own path alone, so each path is granted once: a refusal logged, then the human-owner opens it.
			if [ -z "$rigOpSession" ] && [ -f "$rigScratch/changed-files.txt" ] ; then
				while IFS= read -r opListed ; do
					[ -n "$opListed" ] && [ ! -e "$rigTmp/granted+${opListed//\//+}" ] || continue
					( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_DATA_ROOT \
						MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" "$BASH" -c '
						. "$1" ; shift
						DistroAgentsTools --intern-op-permission-refusal-log "$@"
					' _ "$rigTools" "$rigActor" --session-id "$rigSession" --tool Write --target "$rigRepo/source/$opListed" --reason rig > "$rigTmp/grant.refusal" 2>&1 ) \
						|| rigRefuse "a refusal could not be recorded for $opListed"
					opRefusal="$( LC_ALL=C sed -n 's/^\(refusal-[0-9a-f-]*\)$/\1/p' "$rigTmp/grant.refusal" )" ; opRefusal="${opRefusal%%$'\n'*}"
					[ -n "$opRefusal" ] || rigRefuse "no refusal id was printed for $opListed"
					( cd "$rigWs" && env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_DATA_ROOT \
						MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" "$BASH" -c '
						. "$1" ; shift
						DistroAgentsTools --intern-op-permission-grant-open "$@"
					' _ "$rigTools" human-owner --session-id "$rigSession" --refusal-id "$opRefusal" --kind session > "$rigTmp/grant.open" 2>&1 ) \
						|| rigRefuse "the grant of $opListed could not be opened"
					: > "$rigTmp/granted+${opListed//\//+}"
				done < "$rigScratch/changed-files.txt"
			fi
		;;
	esac
	[ "$opVerb:$rigAutoReview" != apply:yes ] || rigOp "$opResult.review" review "$@"
	env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID \
		MMDAPP="$rigWs" MDAT_SPAWN_AGENT="$rigActor" MDAT_SESSION_ID="${rigOpSession:-$rigSession}" MDAT_APPLY_REVIEW_STUB="$rigStub" \
		MDAT_APPLY_BEFORE_PUT="${MDAT_APPLY_BEFORE_PUT:-}" MDAT_APPLY_BEFORE_CHECK="${MDAT_APPLY_BEFORE_CHECK:-}" "$BASH" -c '
		. "$1" ; shift
		set -e
		DistroAgentsTesting --apply-tool "$@"
	' _ "$rigFn" "$opVerb" "$@" > "$opResult" 2>&1
	printf '%s' "$?" > "$opResult.rc"
}

## The base scenario: live holds a.sh and b.txt, this work adds MINE to each, both marked; the grants outlive a scenario.
rigFresh(){
	rm -rf "$rigWs/.local/temp" "$rigRepo" "$rigScratch"
	mkdir -p "$rigWs/.local/temp" "$rigLiveD" "$rigBaseD" "$rigMineD"
	printf 'one\ntwo\nthree\nfour\nfive\nsix\nseven\neight\n' > "$rigLiveD/a.sh"
	cp -p "$rigLiveD/a.sh" "$rigBaseD/a.sh"
	printf 'alpha\nbeta\n' > "$rigLiveD/b.txt"
	cp -p "$rigLiveD/b.txt" "$rigBaseD/b.txt"
	sed 's/^two$/two MINE/' "$rigLiveD/a.sh" > "$rigMineD/a.sh"
	printf 'alpha\nbeta MINE\n' > "$rigMineD/b.txt"
	printf 'myx/p/d/a.sh\nmyx/p/d/b.txt\n' > "$rigScratch/changed-files.txt"
	cp -p "$rigScratch/changed-files.txt" "$rigScratch/apply-order.txt"
	printf 'myx/p\n' > "$rigScratch/packages.txt"
}

## The base scenario plus c.txt: this work removes b.txt and renames d/c.txt to e/c.txt, the new path listed with no base.
rigRename(){
	rigFresh
	printf 'gamma\n' > "$rigLiveD/c.txt" ; cp -p "$rigLiveD/c.txt" "$rigBaseD/c.txt"
	rm -f "$rigMineD/b.txt"
	mkdir -p "$rigScratch/source/myx/p/e" ; cp -p "$rigLiveD/c.txt" "$rigScratch/source/myx/p/e/c.txt"
	printf 'myx/p/d/b.txt\nmyx/p/d/c.txt\nmyx/p/e/c.txt\n' > "$rigScratch/changed-files.txt"
	cp -p "$rigScratch/changed-files.txt" "$rigScratch/apply-order.txt"
	printf 'myx/p/d/b.txt\n' > "$rigScratch/removals.txt"
	printf 'myx/p/d/c.txt\tmyx/p/e/c.txt\n' > "$rigScratch/renames.txt"
}
rigLiveE="$rigRepo/source/myx/p/e"

echo "-- live at its base --"
rigFresh ; rigOp "$rigTmp/base.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "both files put in place"              "$( grep -c 'two MINE' "$rigLiveD/a.sh" )$( grep -c 'beta MINE' "$rigLiveD/b.txt" )" 11
rigAssert "the lock is given back, no temp left" "$( ls "$rigWs/.local/temp" | wc -l | LC_ALL=C tr -d ' ' ):$( ls "$rigLiveD" | wc -l | LC_ALL=C tr -d ' ' )" 0:2
rigAssert "the apply ends well"                  "$( cat "$rigTmp/base.out.rc" )" 0
rigAssert "each applied file is named by its absolute path, and read back" \
	"$( grep -c -x -F "read-back: $rigLiveD/a.sh, cmp clean against the staged file" "$rigTmp/base.out" ):$( grep -c -x -F "read-back: $rigLiveD/b.txt, cmp clean against the staged file" "$rigTmp/base.out" )" 1:1
rigAssert "and the put line names that path too" \
	"$( grep -c -x -F "put in place (base): myx/p/d/a.sh -> $rigLiveD/a.sh" "$rigTmp/base.out" )" 1

echo "-- live at its base keeps its own mode --"
rigFresh ; chmod 755 "$rigLiveD/a.sh" "$rigBaseD/a.sh" ; chmod 644 "$rigMineD/a.sh"
rigOp "$rigTmp/mode.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "the executable file on live is still executable, its new text in place" "$( [ -x "$rigLiveD/a.sh" ] && printf executable || printf plain ):$( grep -c 'two MINE' "$rigLiveD/a.sh" )" "executable:1"
rigAssert "control: the plain file on live stays plain" "$( [ -x "$rigLiveD/b.txt" ] && printf executable || printf plain )" plain

echo "-- live moved on a line far from this work's: the merge is made now, the other's hunk stays --"
rigFresh ; sed 's/^seven$/seven THEIRS/' "$rigLiveD/a.sh" > "$rigTmp/x" && mv "$rigTmp/x" "$rigLiveD/a.sh"
rigOp "$rigTmp/clean.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "this work's line and the other's both stand" "$( grep -c -e 'two MINE' -e 'seven THEIRS' "$rigLiveD/a.sh" )" 2
rigAssert "reported as merged"                          "$( grep -c 'put in place (merged): myx/p/d/a.sh' "$rigTmp/clean.out" )" 1
rigAssert "the apply ends well"                         "$( cat "$rigTmp/clean.out.rc" )" 0

echo "-- live moved on the very line this work changes: nothing is put in place --"
rigFresh ; sed 's/^two$/two THEIRS/' "$rigLiveD/a.sh" > "$rigTmp/x" && mv "$rigTmp/x" "$rigLiveD/a.sh"
rigOp "$rigTmp/unclean.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "refused, and the second file is untouched" "$( grep -c 'not mergeable cleanly and exactly now: myx/p/d/a.sh' "$rigTmp/unclean.out" ):$( LC_ALL=C grep -c MINE "$rigLiveD/b.txt" )" 1:0
rigAssert "no temp left and the lock is given back"   "$( ls "$rigWs/.local/temp" | wc -l | LC_ALL=C tr -d ' ' ):$( ls "$rigLiveD" | wc -l | LC_ALL=C tr -d ' ' )" 0:2
rigAssert "the apply ends not-ready"                   "$( cat "$rigTmp/unclean.out.rc" )" 4

echo "-- live moves between the staging and the rename of a file --"
rigFresh ; MDAT_APPLY_BEFORE_PUT="printf 'alpha\nbeta\ngamma THEIRS\n' > \"$rigLiveD/b.txt\""
rigOp "$rigTmp/moved.out" apply --repository "$rigRepo" --scratch "$rigScratch"
unset MDAT_APPLY_BEFORE_PUT
rigAssert "the first is in place, the second is not: it moved, and the apply says so" \
	"$( grep -c 'two MINE' "$rigLiveD/a.sh" ):$( grep -c 'gamma THEIRS' "$rigLiveD/b.txt" ):$( LC_ALL=C grep -c MINE "$rigLiveD/b.txt" ):$( grep -c 'myx/p/d/b.txt moved on live after it was staged' "$rigTmp/moved.out" )" 1:1:0:1
rigAssert "no temp left and the lock is given back" "$( ls "$rigWs/.local/temp" | wc -l | LC_ALL=C tr -d ' ' ):$( ls "$rigLiveD" | wc -l | LC_ALL=C tr -d ' ' )" 0:2
rigAssert "the apply ends stopped"                  "$( cat "$rigTmp/moved.out.rc" )" 5

echo "-- a new file --"
rigFresh ; printf 'new line\n' > "$rigMineD/new.sh"
printf 'myx/p/d/new.sh\nmyx/p/d/a.sh\nmyx/p/d/b.txt\n' > "$rigScratch/changed-files.txt"
cp -p "$rigScratch/changed-files.txt" "$rigScratch/apply-order.txt"
rigOp "$rigTmp/new.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "the new file stands on live"          "$( [ -f "$rigLiveD/new.sh" ] && grep -c 'new line' "$rigLiveD/new.sh" || printf '-' )" 1
rigAssert "reported as new"                       "$( grep -c 'put in place (new): myx/p/d/new.sh' "$rigTmp/new.out" )" 1
rigAssert "the apply ends well"                   "$( cat "$rigTmp/new.out.rc" )" 0

echo "-- the floor: a staged shell file that does not parse is refused, and nothing is put in place --"
rigFresh ; printf 'if then\n' > "$rigMineD/a.sh"
rigOp "$rigTmp/parse.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "refused as not done, naming the file on a line of its own, and neither file put in place" \
	"$( cat "$rigTmp/parse.out.rc" ):$( grep -c -x -F 'myx/p/d/a.sh' "$rigTmp/parse.out" ):$( grep -c 'MINE' "$rigLiveD/b.txt" )" "4:1:0"
rigAssert "control: the same work with a file that parses lands" \
	"$( rigFresh ; rigOp "$rigTmp/parse-ok.out" apply --repository "$rigRepo" --scratch "$rigScratch" ; cat "$rigTmp/parse-ok.out.rc" )" "0"
echo "-- the awk floor: a staged .awk whose line holds a statement before its } without a ; is refused --"
rigFresh ; printf '{ print $1 }\n' > "$rigMineD/a.awk"
printf 'myx/p/d/a.awk\nmyx/p/d/a.sh\nmyx/p/d/b.txt\n' > "$rigScratch/changed-files.txt"
cp -p "$rigScratch/changed-files.txt" "$rigScratch/apply-order.txt"
rigOp "$rigTmp/awk.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "refused as not done, naming the file on a line of its own, and no file put in place" \
	"$( cat "$rigTmp/awk.out.rc" ):$( grep -c -x -F 'myx/p/d/a.awk' "$rigTmp/awk.out" ):$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" ):$( LC_ALL=C grep -c MINE "$rigLiveD/b.txt" )" "4:1:0:0"
rigFresh ; printf '{ print $1; }\n' > "$rigMineD/a.awk"
printf 'myx/p/d/a.awk\nmyx/p/d/a.sh\nmyx/p/d/b.txt\n' > "$rigScratch/changed-files.txt"
cp -p "$rigScratch/changed-files.txt" "$rigScratch/apply-order.txt"
rigOp "$rigTmp/awk-ok.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "control: the same work with an awk line that holds the ; lands" \
	"$( cat "$rigTmp/awk-ok.out.rc" )$( grep -c -e 'put in place (new): myx/p/d/a.awk' "$rigTmp/awk-ok.out" )" "01"
rigAssert "and the clean awk file stands on live" "$( [ -f "$rigLiveD/a.awk" ] && printf kept || printf gone )" kept
rigFresh ; printf '{ print $1 }\n' > "$rigLiveD/c.awk"
cp -p "$rigLiveD/c.awk" "$rigBaseD/c.awk"
printf '{ print $1 }\n{ x = \"}\" ; }\n# a } here\n' > "$rigMineD/c.awk"
printf 'myx/p/d/c.awk\nmyx/p/d/a.sh\nmyx/p/d/b.txt\n' > "$rigScratch/changed-files.txt"
cp -p "$rigScratch/changed-files.txt" "$rigScratch/apply-order.txt"
rigOp "$rigTmp/awk-old.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "control: an awk file adding no such line lands, though live already holds one, and a } in a string or a comment is no such line" \
	"$( cat "$rigTmp/awk-old.out.rc" )" "0"

echo "-- the shell floor: a staged shell file that adds a path written by hand under the system temp folder is refused --"
rigFresh ; printf 'cp x /%s/y\n' tmp >> "$rigMineD/a.sh"
rigOp "$rigTmp/tmppath.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "refused as not done, naming the file on a line of its own, and neither file put in place" \
	"$( cat "$rigTmp/tmppath.out.rc" ):$( grep -c -x -F 'myx/p/d/a.sh' "$rigTmp/tmppath.out" ):$( grep -c 'MINE' "$rigLiveD/b.txt" )" "4:1:0"
rigFresh ; printf 'cp x /%s/y\n' tmp >> "$rigLiveD/a.sh"
cp -p "$rigLiveD/a.sh" "$rigBaseD/a.sh"
sed 's/^two$/two MINE/' "$rigLiveD/a.sh" > "$rigMineD/a.sh"
printf '## see /%s/z\n' tmp >> "$rigMineD/a.sh"
rigOp "$rigTmp/tmppath-ok.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "control: a comment holding that path, and a path live already holds, land" \
	"$( cat "$rigTmp/tmppath-ok.out.rc" ):$( grep -c 'two MINE' "$rigLiveD/a.sh" )" "0:1"

echo "-- the shell floor: a staged shell file that adds an in-place sed with no backup suffix is refused --"
rigFresh ; printf '%s -i s/a/b/ f\n' sed >> "$rigMineD/a.sh"
rigOp "$rigTmp/sedi.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "refused as not done, naming the file on a line of its own, and neither file put in place" \
	"$( cat "$rigTmp/sedi.out.rc" ):$( grep -c -x -F 'myx/p/d/a.sh' "$rigTmp/sedi.out" ):$( grep -c 'MINE' "$rigLiveD/b.txt" )" "4:1:0"
rigFresh ; printf '%s -i s/a/b/ f\n' sed >> "$rigLiveD/a.sh"
cp -p "$rigLiveD/a.sh" "$rigBaseD/a.sh"
sed 's/^two$/two MINE/' "$rigLiveD/a.sh" > "$rigMineD/a.sh"
printf '%s -i.bak s/a/b/ f\n' sed >> "$rigMineD/a.sh"
rigOp "$rigTmp/sedi-ok.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "control: a suffixed one, and a bare one live already holds, land" \
	"$( cat "$rigTmp/sedi-ok.out.rc" ):$( grep -c 'two MINE' "$rigLiveD/a.sh" )" "0:1"

## A rig package whose live MAGIC.md names the command; the Other section and a bullet of more than one backticked command print the root, so each would refuse if run.
rigGate(){ ## the rows live's gate.txt holds, the rows the copy's holds
	rigFresh
	printf '# p\n\n## Apply gate\n\n- `cat {root}/d/gate.txt`\n- `echo {root}` and more\n\n## Other\n\n- `echo {root}`\n' > "$rigRepo/source/myx/p/MAGIC.md"
	printf '%s\n' "$1" > "$rigLiveD/gate.txt" ; printf '%s\n' "$2" > "$rigMineD/gate.txt"
	cp -p "$rigLiveD/gate.txt" "$rigBaseD/gate.txt" ; printf 'myx/p/d/gate.txt\n' | tee -a "$rigScratch/changed-files.txt" >> "$rigScratch/apply-order.txt"
}
echo "-- the extras: a command of the package's Apply gate that prints a row on the copy that live's does not is refused --"
rigGate 'row one' $'row one\nrow two'
rigOp "$rigTmp/gate.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "refused as not done, the command and the added row listed, not the row live holds, and neither file put in place" \
	"$( cat "$rigTmp/gate.out.rc" ):$( grep -c -x -F 'cat {root}/d/gate.txt' "$rigTmp/gate.out" ):$( grep -c -x "$( printf '\trow two' )" "$rigTmp/gate.out" ):$( grep -c 'row one' "$rigTmp/gate.out" ):$( grep -c 'MINE' "$rigLiveD/b.txt" )" "4:1:1:0:0"
rigAssert "control: the same rows on both lands" \
	"$( rigGate 'row one' 'row one' ; rigOp "$rigTmp/gate-ok.out" apply --repository "$rigRepo" --scratch "$rigScratch" ; cat "$rigTmp/gate-ok.out.rc" ):$( grep -c 'two MINE' "$rigLiveD/a.sh" )" "0:1"
rigAssert "control: a row whose finding only moved to another line lands" \
	"$( rigGate 'trivial d/x.sh:12 F' 'trivial d/x.sh:19 F' ; rigOp "$rigTmp/gate-moved.out" apply --repository "$rigRepo" --scratch "$rigScratch" ; cat "$rigTmp/gate-moved.out.rc" ):$( grep -c 'two MINE' "$rigLiveD/a.sh" )" "0:1"
rigAssert "control: a row only live holds lands" \
	"$( rigGate $'row one\nrow two' 'row one' ; rigOp "$rigTmp/gate-less.out" apply --repository "$rigRepo" --scratch "$rigScratch" ; cat "$rigTmp/gate-less.out.rc" ):$( grep -c 'two MINE' "$rigLiveD/a.sh" )" "0:1"
rigGate 'row one' $'row one\nrow two'
printf '# p\n\n## Other\n\n- `cat {root}/d/gate.txt`\n' > "$rigRepo/source/myx/p/MAGIC.md"
rigOp "$rigTmp/gate-none.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "control: a package whose MAGIC.md has no Apply gate section lands, though the copy differs" \
	"$( cat "$rigTmp/gate-none.out.rc" ):$( grep -c 'two MINE' "$rigLiveD/a.sh" )" "0:1"

echo "-- the read gate: a lane lands only after a reader passed its diff --"
rigAutoReview=no
rigFresh ; rigOp "$rigTmp/noreview.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "no review: refused with one plain line, and nothing put in place" \
	"$( cat "$rigTmp/noreview.out.rc" ):$( grep -c '^⛔ APPLY REFUSED: no review of this diff' "$rigTmp/noreview.out" ):$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" )" "4:1:0"
## The review starts: the spawn proxy is called with a --dispatch-doc mode, so its option gate lets the call through.
## The rig workspace names a tier preset, without which the proxy stops before it looks for the console.
mkdir -p "$rigWs/.local/.agents" || rigRefuse "the rig settings folder could not be made"
printf 'SPAWN_TIER_NORMAL=rig-cli\n' > "$rigWs/.local/.agents/magic-team.agent.env" || rigRefuse "the rig settings could not be written"
printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigWs/.local/.agents/preset-rig-cli.agent.env" || rigRefuse "the rig preset could not be written"
rigFresh ; env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID -u MDAT_SESSION_ID -u MDAT_SPAWN_AGENT -u MDAT_APPLY_REVIEW_STUB \
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigTmp/data" "$BASH" -c '
	. "$1" ; shift
	DistroAgentsTesting --apply-tool review --repository "$1" --scratch "$2"
' _ "$rigFn" "$rigRepo" "$rigScratch" > "$rigTmp/start.out" 2>&1
rigAssert "the review calls the proxy with a dispatch-doc mode: the proxy is past its option gate, at the rig's missing console" \
	"$( grep -c -F -- '--dispatch-doc:create|reuse|none is required' "$rigTmp/start.out" ):$( grep -c -F 'DistroAgentsConsole.sh is not executable' "$rigTmp/start.out" )" "0:1"
rigFresh ; rigOp "$rigTmp/pass.review" review --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a PASS review is kept: the diff's checksum on its first line, the verdict on its last" \
	"$( cat "$rigTmp/pass.review.rc" ):$( [ "$( cksum < "$rigScratch/review.diff" )" = "$( LC_ALL=C sed -n 1p "$rigScratch/review.txt" )" ] && printf same || printf differ ):$( sed -n '$p' "$rigScratch/review.txt" )" "0:same:VERDICT: PASS"
rigAssert "while the reader works, review.txt says so and holds no verdict of an earlier run" "$( cat "$rigStub.seen" )" "REVIEW NOT FINISHED: no verdict yet"
rigAssert "the routine session is given a task: the review scope line naming the diff, the changed files and the source folder of the lane" \
	"$( grep -c -x -F "review-scope: diff $rigScratch/review.diff" "$rigStub.task" ):$( grep -c -F "$rigScratch/changed-files.txt" "$rigStub.task" ):$( grep -c -F "$rigScratch/source" "$rigStub.task" )" 1:1:1
rigAssert "and asks for the verdict in the one form the gate reads" \
	"$( grep -c -x -F 'End the findings of your handback with the verdict on its own line: VERDICT: PASS or VERDICT: RETURN. Only the handback is read, not your final answer.' "$rigStub.task" )" 1
rigOp "$rigTmp/pass.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "the control: the same lane, reviewed and unedited, applies" "$( cat "$rigTmp/pass.out.rc" ):$( grep -c 'two MINE' "$rigLiveD/a.sh" )" 0:1
rigFresh ; rigOp "$rigTmp/stale.review" review --repository "$rigRepo" --scratch "$rigScratch" ; printf 'more\n' >> "$rigMineD/b.txt"
rigOp "$rigTmp/stale.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "an edit after the review: refused with one plain line, and nothing put in place" \
	"$( cat "$rigTmp/stale.out.rc" ):$( grep -c '^⛔ APPLY REFUSED: the diff changed after its review' "$rigTmp/stale.out" ):$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" )" "4:1:0"
rigFresh ; rigOp "$rigTmp/list.review" review --repository "$rigRepo" --scratch "$rigScratch" ; printf 'myx/p/d/b.txt\n' > "$rigScratch/removals.txt"
rigOp "$rigTmp/list.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a removals.txt written after the review changes the diff: refused as stale, and nothing put in place" \
	"$( cat "$rigTmp/list.out.rc" ):$( grep -c '^⛔ APPLY REFUSED: the diff changed after its review' "$rigTmp/list.out" ):$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" )" "4:1:0"
printf 'myx/p/d/a.sh:2: shell.md, a bare name: rename it\nFINDINGS: 1\nVERDICT: RETURN\n' > "$rigStub.reply"
rigFresh ; rigOp "$rigTmp/fail.review" review --repository "$rigRepo" --scratch "$rigScratch" ; rigOp "$rigTmp/fail.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a RETURN review: the review ends 4, the apply is refused with one plain line, and nothing is put in place" \
	"$( cat "$rigTmp/fail.review.rc" ):$( cat "$rigTmp/fail.out.rc" ):$( grep -c -x '⛔ APPLY REFUSED: the review did not pass: VERDICT: RETURN' "$rigTmp/fail.out" ):$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" )" "4:4:1:0"
printf 'VERDICT: FAIL\n' > "$rigStub.reply"
rigFresh ; rigOp "$rigTmp/failword.review" review --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a FAIL review ends 4 as well" "$( cat "$rigTmp/failword.review.rc" )" 4
printf 'myx/p/d/a.sh: no line fails a check\nFINDINGS: 0\nVERDICT: PASS\nHanded back; waiting for further instructions.\n' > "$rigStub.reply"
rigFresh ; rigOp "$rigTmp/late.review" review --repository "$rigRepo" --scratch "$rigScratch" ; rigOp "$rigTmp/late.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a PASS followed by the closing line of a handback: the review ends 0, is kept under the diff's checksum with the verdict last, and the apply goes through" \
	"$( cat "$rigTmp/late.review.rc" ):$( [ "$( cksum < "$rigScratch/review.diff" )" = "$( LC_ALL=C sed -n 1p "$rigScratch/review.txt" )" ] && printf same || printf differ ):$( sed -n '$p' "$rigScratch/review.txt" ):$( cat "$rigTmp/late.out.rc" ):$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" )" "0:same:VERDICT: PASS:0:1"
printf 'myx/p/d/a.sh: no line fails a check\nFINDINGS: 0 VERDICT: PASS\n' > "$rigStub.reply"
rigFresh ; rigOp "$rigTmp/inline.review" review --repository "$rigRepo" --scratch "$rigScratch" ; rigOp "$rigTmp/inline.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a VERDICT: PASS ending a findings line: the review ends 0, is kept under the diff's checksum, and the apply goes through" \
	"$( cat "$rigTmp/inline.review.rc" ):$( [ "$( cksum < "$rigScratch/review.diff" )" = "$( LC_ALL=C sed -n 1p "$rigScratch/review.txt" )" ] && printf same || printf differ ):$( sed -n '$p' "$rigScratch/review.txt" ):$( cat "$rigTmp/inline.out.rc" ):$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" )" "0:same:FINDINGS: 0 VERDICT: PASS:0:1"
printf 'a.sh:2: a bare name\nFINDINGS: 1 VERDICT: RETURN\n' > "$rigStub.reply"
rigFresh ; rigOp "$rigTmp/inlineret.review" review --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a VERDICT: RETURN ending a findings line: the review ends 4" "$( cat "$rigTmp/inlineret.review.rc" ):$( sed -n '$p' "$rigScratch/review.txt" )" "4:FINDINGS: 1 VERDICT: RETURN"
printf 'a.sh:2: a bare name\nFINDINGS: 1\nVERDICT: RETURN\nHanded back; waiting for further instructions.\n' > "$rigStub.reply"
rigFresh ; rigOp "$rigTmp/lateret.review" review --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a RETURN followed by the closing line of a handback ends 4" "$( cat "$rigTmp/lateret.review.rc" )" 4
printf 'VERDICT: PASS\nFINDINGS: 1\nVERDICT: RETURN\nHanded back; waiting for further instructions.\n' > "$rigStub.reply"
rigFresh ; rigOp "$rigTmp/lastv.review" review --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "the last verdict line decides: a PASS before a RETURN ends 4" "$( cat "$rigTmp/lastv.review.rc" )" 4
printf 'Looks fine to me.\n' > "$rigStub.reply"
rigFresh ; rigOp "$rigTmp/nov.review" review --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a reply with no verdict line ends 4" "$( cat "$rigTmp/nov.review.rc" )" 4
: > "$rigStub.reply"
rigFresh ; rigOp "$rigTmp/blank.review" review --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "an empty reply: the review ends 1, and REVIEWER UNREACHABLE is what it keeps" \
	"$( cat "$rigTmp/blank.review.rc" ):$( grep -c '^REVIEWER UNREACHABLE: ' "$rigTmp/blank.review" ):$( sed -n '$p' "$rigScratch/review.txt" )" "1:1:REVIEWER UNREACHABLE: its answer was empty or it failed"
rm -f "$rigStub.reply"
rigFresh ; rigOp "$rigTmp/gone.review" review --repository "$rigRepo" --scratch "$rigScratch" ; rigOp "$rigTmp/gone.apply" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a reader that cannot be reached: the review ends 1, the apply is refused with the reason, and nothing is put in place" \
	"$( cat "$rigTmp/gone.review.rc" ):$( cat "$rigTmp/gone.apply.rc" ):$( grep -c -x -e '⛔ APPLY REFUSED: the review did not pass: REVIEWER UNREACHABLE: its answer was empty or it failed' "$rigTmp/gone.apply" ):$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" )" "1:4:1:0"
printf 'VERDICT: PASS\n' > "$rigStub.reply"
rigFresh ; cp -p "$rigBaseD/a.sh" "$rigMineD/a.sh" ; cp -p "$rigBaseD/b.txt" "$rigMineD/b.txt" ; rigOp "$rigTmp/empty.review" review --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a lane that changes nothing has nothing to review: the review ends 1 and keeps no verdict" \
	"$( cat "$rigTmp/empty.review.rc" ):$( grep -c 'nothing to review' "$rigTmp/empty.review" ):$( [ -e "$rigScratch/review.txt" ] && printf kept || printf none )" "1:1:none"
rigRelDir="$rigWs/.local/agents/release-candidate"
rigFresh ; rm -rf "$rigRelDir" ; mkdir -p "$rigRelDir" && rsync -a "$rigScratch/" "$rigRelDir/" || rigRefuse "the release candidate could not be laid"
rigOp "$rigTmp/cand.out" apply --repository "$rigRepo" --scratch "$rigRelDir"
rigAssert "the release candidate itself applies with no review: each lane in it passed one when it was added" "$( cat "$rigTmp/cand.out.rc" ):$( grep -c 'two MINE' "$rigLiveD/a.sh" )" 0:1
rigFresh ; rm -rf "$rigRelDir" ; mkdir -p "$rigRelDir-copy" && rsync -a "$rigScratch/" "$rigRelDir-copy/" || rigRefuse "the copy could not be laid"
rigOp "$rigTmp/copy.out" apply --repository "$rigRepo" --scratch "$rigRelDir-copy"
rigAssert "control: a copy of it under another name is a lane, refused for want of a review" "$( cat "$rigTmp/copy.out.rc" ):$( grep -c '^⛔ APPLY REFUSED: no review of this diff' "$rigTmp/copy.out" ):$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" )" 4:1:0
rm -rf "$rigRelDir-copy"
rigAutoReview=yes

echo "-- plan: the dry run, read-only, with the removed and added lines --"
rigFresh ; rigOp "$rigTmp/plan.out" plan --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "names each at its base with what this work removes and adds" "$( grep -c 'at base:' "$rigTmp/plan.out" ):$( grep -c '1 removed, 1 added' "$rigTmp/plan.out" ):$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" )" 2:2:0
rigAssert "the plan ends well and read-only"      "$( cat "$rigTmp/plan.out.rc" )" 0

echo "-- plan whose removed lines differ: live moved on the very line --"
rigFresh ; sed 's/^two$/two THEIRS/' "$rigLiveD/a.sh" > "$rigTmp/x" && mv "$rigTmp/x" "$rigLiveD/a.sh"
rigOp "$rigTmp/planbad.out" plan --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "refused, and read-only" "$( grep -c 'MOVED, DOES NOT MERGE: myx/p/d/a.sh' "$rigTmp/planbad.out" ):$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" )" 1:0
rigAssert "the plan ends not-ready" "$( cat "$rigTmp/planbad.out.rc" )" 4

echo "-- mark: a base taken after the edit is refused --"
rigFresh ; sed 's/^two$/two EDITED/' "$rigLiveD/a.sh" > "$rigMineD/a.sh" ; : > "$rigScratch/changed-files.txt"
rigOp "$rigTmp/markbad.out" mark --repository "$rigRepo" --scratch "$rigScratch" myx/p/d/a.sh
rigAssert "refused: the scratch copy is not live's text now" "$( grep -c 'REFUSED: myx/p/d/a.sh' "$rigTmp/markbad.out" ):$( grep -c 'not live.s text now' "$rigTmp/markbad.out" )" 1:1
rigAssert "and not listed"                                    "$( grep -c '^myx/p/d/a.sh$' "$rigScratch/changed-files.txt" || : )" 0

echo "-- mark: a fresh lane, no base and an empty changed list, is started by mark alone --"
rigFresh ; : > "$rigScratch/changed-files.txt" ; rm -rf "$rigScratch/base"
cp -p "$rigLiveD/a.sh" "$rigMineD/a.sh" ; cp -p "$rigLiveD/b.txt" "$rigMineD/b.txt"
rigOp "$rigTmp/markfresh.out" mark --repository "$rigRepo" --scratch "$rigScratch" myx/p/d/a.sh myx/p/d/b.txt myx/p/d/a.sh
rigAssert "each marked once and listed once, the repeat dropped" "$( grep -c 'marked: ' "$rigTmp/markfresh.out" ):$( grep -c '^myx/p/d/a.sh$' "$rigScratch/changed-files.txt" ):$( grep -c '^myx/p/d/b.txt$' "$rigScratch/changed-files.txt" )" 2:1:1
rigAssert "the base of each is live's text now" "$( cmp -s "$rigLiveD/a.sh" "$rigBaseD/a.sh" && printf a )$( cmp -s "$rigLiveD/b.txt" "$rigBaseD/b.txt" && printf b )" ab

echo "-- mark: a file that is still live's text is marked, with its base --"
rigFresh ; : > "$rigScratch/changed-files.txt" ; cp -p "$rigLiveD/a.sh" "$rigMineD/a.sh"
rigOp "$rigTmp/mark.out" mark --repository "$rigRepo" --scratch "$rigScratch" myx/p/d/a.sh
rigAssert "marked and listed"           "$( grep -c 'marked: myx/p/d/a.sh' "$rigTmp/mark.out" ):$( grep -c '^myx/p/d/a.sh$' "$rigScratch/changed-files.txt" )" 1:1
rigAssert "its base is live's text now" "$( cmp -s "$rigLiveD/a.sh" "$rigBaseD/a.sh" && printf yes || printf no )" yes

echo "-- level: an unmarked file already edited is not overwritten --"
rm -rf "$rigRepo" "$rigScratch" ; mkdir -p "$rigLiveD" "$rigMineD"
printf 'one\ntwo\nthree\n' > "$rigLiveD/a.sh"
printf 'one\ntwo EDITED\nthree\n' > "$rigMineD/a.sh"
printf 'myx/p\n' > "$rigScratch/packages.txt" ; : > "$rigScratch/changed-files.txt"
printf '%s %s\n' 'myx/p/d/a.sh' "$( cksum < "$rigLiveD/a.sh" | awk '{ print $1 "-" $2 ; }' )" > "$rigScratch/levelled.sums"
rigOp "$rigTmp/levelbad.out" level --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "refused, and left alone" "$( grep -c 'EDITED UNMARKED: myx/p/d/a.sh' "$rigTmp/levelbad.out" ):$( grep -c 'two EDITED' "$rigMineD/a.sh" )" 1:1
rigAssert "the level ends in conflict" "$( cat "$rigTmp/levelbad.out.rc" )" 1

echo "-- level: a file a level brought from live and live no longer holds is removed from the scratch --"
rm -rf "$rigRepo" "$rigScratch" ; mkdir -p "$rigLiveD" "$rigMineD"
printf 'one\ntwo\nthree\n' > "$rigLiveD/a.sh"
cp -p "$rigLiveD/a.sh" "$rigMineD/a.sh"
printf 'gone\n' > "$rigMineD/c.txt"
printf 'myx/p\n' > "$rigScratch/packages.txt" ; : > "$rigScratch/changed-files.txt"
printf '%s %s\n' 'myx/p/d/c.txt' "$( cksum < "$rigMineD/c.txt" | awk '{ print $1 "-" $2 ; }' )" > "$rigScratch/levelled.sums"
rigOp "$rigTmp/leveldel.out" level --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "removed, and said so" "$( grep -c 'gone from live, removed from the scratch (not mine): myx/p/d/c.txt' "$rigTmp/leveldel.out" ):$( [ -f "$rigMineD/c.txt" ] && printf kept || printf gone )" 1:gone
rigAssert "the level ends well" "$( cat "$rigTmp/leveldel.out.rc" )" 0

echo "-- level: a new file the builder made and has not marked yet is kept --"
rm -rf "$rigRepo" "$rigScratch" ; mkdir -p "$rigLiveD" "$rigMineD"
printf 'one\ntwo\nthree\n' > "$rigLiveD/a.sh"
cp -p "$rigLiveD/a.sh" "$rigMineD/a.sh"
printf 'a draft\n' > "$rigMineD/draft.md"
printf 'level brought it, the builder edited it\n' > "$rigMineD/edited.txt"
printf 'myx/p\n' > "$rigScratch/packages.txt" ; : > "$rigScratch/changed-files.txt"
printf '%s %s\n' 'myx/p/d/edited.txt' "$( printf 'as level left it\n' | cksum | awk '{ print $1 "-" $2 ; }' )" > "$rigScratch/levelled.sums"
rigOp "$rigTmp/levelnew.out" level --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "the draft and the edited file are kept, and said to be new and unmarked" \
	"$( grep -c -e 'new, unmarked: myx/p/d/draft.md' -e 'new, unmarked: myx/p/d/edited.txt' "$rigTmp/levelnew.out" ):$( [ -f "$rigMineD/draft.md" ] && [ -f "$rigMineD/edited.txt" ] && printf kept || printf gone )" 2:kept
rigAssert "the level ends well" "$( cat "$rigTmp/levelnew.out.rc" )" 0

echo "-- level: a repository nested in a package keeps its .git out of the scratch --"
rigFresh
mkdir -p "$rigLiveD/inner/.git/refs" "$rigMineD/inner"
printf 'ref: refs/heads/main\n' > "$rigLiveD/inner/.git/HEAD"
printf 'inner tracked\n' > "$rigLiveD/inner/tracked.txt"
rigOp "$rigTmp/levelgit.out" level --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "the nested repository's own files are brought, and its .git is not" \
	"$( [ -f "$rigMineD/inner/tracked.txt" ] && echo tracked ):$( [ -e "$rigMineD/inner/.git" ] && echo git-copied || echo no-git ):$( grep -c '/\.git/' "$rigTmp/levelgit.out" )" "tracked:no-git:0"

echo "-- level: a file whose name is not ASCII is levelled under the name live gives it --"
rigFresh
rigOddName="$( printf 'note-\360\237\223\213.txt' )"
printf 'odd name\n' > "$rigLiveD/$rigOddName"
rigOp "$rigTmp/levelodd.out" level --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "it is brought from live, and the level ends well" \
	"$( cmp -s "$rigLiveD/$rigOddName" "$rigMineD/$rigOddName" && echo same || echo missing ):$( cat "$rigTmp/levelodd.out.rc" )" "same:0"

rigTempLeft(){ ls "$rigWs/.local/temp" | wc -l | LC_ALL=C tr -d ' ' ; }

echo "-- a rename and a removal at their base: written first, removed last, each step recorded --"
rigRename ; rigOp "$rigTmp/ren.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "the new path stands, both sources are gone" \
	"$( [ -f "$rigLiveE/c.txt" ] && printf new )$( [ -e "$rigLiveD/c.txt" ] || printf '%s' -old )$( [ -e "$rigLiveD/b.txt" ] || printf '%s' -removed )" "new-old-removed"
rigAssert "the removals come after every write" \
	"$( awk '/^put in place/ { putAt = NR ; } /^removed:/ && !removedAt { removedAt = NR ; } END { print ( putAt && removedAt && putAt < removedAt ) ? "after" : "before" ; }' "$rigTmp/ren.out" )" after
rigAssert "each step is in the record" \
	"$( awk -F'\t' 'NF == 3 && ( $1 " " $2 == "put myx/p/e/c.txt" || $1 " " $2 == "removed myx/p/d/b.txt" || $1 " " $2 == "removed myx/p/d/c.txt" ) { stepCount++ ; } END { print stepCount + 0 ; }' "$rigScratch/applied-steps.txt" 2> /dev/null )" 3
rigAssert "the removal and the renamed file are read back by their absolute paths" \
	"$( grep -c -x -F "removed: myx/p/d/b.txt -> $rigLiveD/b.txt" "$rigTmp/ren.out" ):$( grep -c -x -F "put in place (new): myx/p/e/c.txt -> $rigLiveE/c.txt" "$rigTmp/ren.out" ):$( grep -c -x -F "read-back: $rigLiveE/c.txt, cmp clean against the staged file" "$rigTmp/ren.out" )" 1:1:1
rigAssert "and the removal's read-back says the path is gone" \
	"$( grep -c -x -F "read-back: $rigLiveD/b.txt, gone from live" "$rigTmp/ren.out" )" 1

echo "-- a record line of another work is no step of this one --"
rigRename ; printf 'put\tp/e/c.txt\tsome-other-work\n' > "$rigScratch/applied-steps.txt" ; mkdir -p "$rigLiveE" ; cp -p "$rigScratch/source/myx/p/e/c.txt" "$rigLiveE/c.txt"
rigOp "$rigTmp/stale.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "not taken as done: the new path is already on live, and the apply refuses" \
	"$( grep -c 'done already' "$rigTmp/stale.out" ):$( grep -c 'EXISTS on live, though new in this work: myx/p/e/c.txt' "$rigTmp/stale.out" ):$( cat "$rigTmp/stale.out.rc" )" 0:1:4

echo "-- a removed file back on live by the check: STILL ON LIVE, and not ended well --"
rigRename ; MDAT_APPLY_BEFORE_CHECK="printf 'back\n' > \"$rigLiveD/b.txt\""
rigOp "$rigTmp/still.out" apply --repository "$rigRepo" --scratch "$rigScratch"
unset MDAT_APPLY_BEFORE_CHECK
rigAssert "said, and the apply ends 6 with the lock given back" "$( grep -c 'STILL ON LIVE: myx/p/d/b.txt' "$rigTmp/still.out" ):$( cat "$rigTmp/still.out.rc" ):$( rigTempLeft )" 1:6:0

echo "-- a shell file that no longer parses on live by the check: SYNTAX AFTER APPLY, and not ended well --"
rigFresh ; MDAT_APPLY_BEFORE_CHECK="printf 'if then\n' > \"$rigLiveD/a.sh\""
rigOp "$rigTmp/syntax.out" apply --repository "$rigRepo" --scratch "$rigScratch"
unset MDAT_APPLY_BEFORE_CHECK
rigAssert "said, and the apply ends 7 with the lock given back" "$( grep -c 'SYNTAX AFTER APPLY: myx/p/d/a.sh' "$rigTmp/syntax.out" ):$( cat "$rigTmp/syntax.out.rc" ):$( rigTempLeft )" 1:7:0

echo "-- plan and apply with no packages.txt: an error, rc 1 --"
rigRename ; rm -f "$rigScratch/packages.txt"
rigOp "$rigTmp/nopkg.plan" plan --repository "$rigRepo" --scratch "$rigScratch"
rigOp "$rigTmp/nopkg.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "both refuse, naming packages.txt" "$( grep -c 'packages.txt is not there' "$rigTmp/nopkg.plan" "$rigTmp/nopkg.out" | awk -F: '{ hitCount += $NF ; } END { print hitCount + 0 ; }' ):$( cat "$rigTmp/nopkg.plan.rc" ):$( cat "$rigTmp/nopkg.out.rc" )" 2:1:1
rigAssert "the lock is given back, the unmarked a.sh untouched" "$( rigTempLeft ):$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" )" 0:0
rigAssert "the apply ends well" "$( cat "$rigTmp/ren.out.rc" )" 0

echo "-- plan of a rename and a removal: named, read-only --"
rigRename ; rigOp "$rigTmp/renplan.out" plan --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "the rename and the removal are named, nothing changed" \
	"$( grep -c -x -e 'rename: myx/p/d/c.txt -> myx/p/e/c.txt (this work: 0 removed, 0 added)' -e 'remove: myx/p/d/b.txt' "$rigTmp/renplan.out" ):$( [ -f "$rigLiveD/b.txt" ] && [ ! -e "$rigLiveE/c.txt" ] && printf same )" 2:same
rigAssert "the plan ends well" "$( cat "$rigTmp/renplan.out.rc" )" 0

echo "-- a removal source live changed since its base: never merged, refused --"
rigRename ; printf 'alpha\nbeta\ngamma THEIRS\n' > "$rigLiveD/b.txt"
rigOp "$rigTmp/remmoved.plan" plan --repository "$rigRepo" --scratch "$rigScratch"
rigOp "$rigTmp/remmoved.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "the plan and the apply refuse it, and nothing is put or removed" \
	"$( grep -c 'never merged: myx/p/d/b.txt' "$rigTmp/remmoved.plan" ):$( grep -c 'never merged: myx/p/d/b.txt' "$rigTmp/remmoved.out" ):$( [ -f "$rigLiveD/c.txt" ] && [ ! -e "$rigLiveE/c.txt" ] && printf untouched )" 1:1:untouched
rigAssert "both end not-ready, the lock given back" "$( cat "$rigTmp/remmoved.plan.rc" ):$( cat "$rigTmp/remmoved.out.rc" ):$( rigTempLeft )" 4:4:0

echo "-- a marked file gone on live: level, plan and apply say so --"
rigRename ; rm -f "$rigLiveD/b.txt" "$rigLiveD/a.sh"
printf 'myx/p/d/a.sh\nmyx/p/d/b.txt\nmyx/p/d/c.txt\nmyx/p/e/c.txt\n' > "$rigScratch/changed-files.txt" ; cp -p "$rigScratch/changed-files.txt" "$rigScratch/apply-order.txt"
rigOp "$rigTmp/gone.level" level --repository "$rigRepo" --scratch "$rigScratch"
rigOp "$rigTmp/gone.plan" plan --repository "$rigRepo" --scratch "$rigScratch"
rigOp "$rigTmp/gone.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "level: a conflict naming each" "$( grep -c -e 'GONE on live: myx/p/d/a.sh' -e 'GONE on live: myx/p/d/b.txt' "$rigTmp/gone.level" ):$( cat "$rigTmp/gone.level.rc" )" 2:1
rigAssert "plan: gone on live, naming each" "$( grep -c -e 'GONE on live: myx/p/d/a.sh' -e 'GONE on live: myx/p/d/b.txt' "$rigTmp/gone.plan" ):$( cat "$rigTmp/gone.plan.rc" )" 2:4
rigAssert "apply: gone on live, nothing done" "$( grep -c 'GONE on live: myx/p/d/' "$rigTmp/gone.out" ):$( cat "$rigTmp/gone.out.rc" ):$( [ -f "$rigLiveD/c.txt" ] && printf kept )" 1:4:kept

echo "-- a removal source moves between the staging and its removal --"
rigRename ; MDAT_APPLY_BEFORE_PUT="printf 'alpha\nbeta\ngamma THEIRS\n' > \"$rigLiveD/b.txt\""
rigOp "$rigTmp/remlate.out" apply --repository "$rigRepo" --scratch "$rigScratch"
unset MDAT_APPLY_BEFORE_PUT
rigAssert "the write is done, the moved file is not removed, and the apply says so" \
	"$( [ -f "$rigLiveE/c.txt" ] && printf put ):$( grep -c 'gamma THEIRS' "$rigLiveD/b.txt" ):$( grep -c 'myx/p/d/b.txt moved on live after it was staged' "$rigTmp/remlate.out" )" put:1:1
rigAssert "the apply ends stopped, the lock given back" "$( cat "$rigTmp/remlate.out.rc" ):$( rigTempLeft )" 5:0

echo "-- resume: the same apply again, once live is back at the base, finishes from the record --"
printf 'alpha\nbeta\n' > "$rigLiveD/b.txt"
rigOp "$rigTmp/resume.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "the recorded write is taken as done, the removals are made" \
	"$( grep -c 'done already (record): myx/p/e/c.txt' "$rigTmp/resume.out" ):$( [ -e "$rigLiveD/b.txt" ] || printf gone )$( [ -e "$rigLiveD/c.txt" ] || printf '%s' -gone ):$( cat "$rigTmp/resume.out.rc" )" "1:gone-gone:0"

echo "-- the path rules --"
rigRename ; printf 'myx/p/d/c.txt myx/p/e/c.txt\n' > "$rigScratch/renames.txt"
rigOp "$rigTmp/path.tab" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a renames line not parted by one tab is refused" "$( grep -c 'renames.txt: not <old><TAB><new>' "$rigTmp/path.tab" ):$( cat "$rigTmp/path.tab.rc" ):$( [ -f "$rigLiveD/b.txt" ] && printf kept )" 1:4:kept
rigRename ; printf 'myx/p/d/../d/b.txt\n' > "$rigScratch/removals.txt"
printf 'myx/p/d/../d/b.txt\nmyx/p/d/c.txt\nmyx/p/e/c.txt\n' > "$rigScratch/changed-files.txt" ; cp -p "$rigScratch/changed-files.txt" "$rigScratch/apply-order.txt"
rigOp "$rigTmp/path.dots" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a path with .. is refused" "$( grep -c 'PATH REFUSED: myx/p/d/../d/b.txt' "$rigTmp/path.dots" ):$( cat "$rigTmp/path.dots.rc" ):$( [ -f "$rigLiveD/b.txt" ] && printf kept )" 1:4:kept
rigRename ; printf 'q\n' > "$rigScratch/packages.txt"
rigOp "$rigTmp/path.pkg" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a path outside the listed packages is refused" "$( grep -c 'PATH REFUSED: myx/p/' "$rigTmp/path.pkg" ):$( cat "$rigTmp/path.pkg.rc" ):$( [ -f "$rigLiveD/b.txt" ] && printf kept )" 1:4:kept
rigRename ; printf 'p\n' > "$rigScratch/packages.txt"
rigOp "$rigTmp/path.pkgfmt" level --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a packages.txt row with no namespace is refused at level" "$( grep -c 'packages.txt holds <namespace>/<package>' "$rigTmp/path.pkgfmt" ):$( cat "$rigTmp/path.pkgfmt.rc" )" 1:1
rigRename ; mv "$rigLiveD/b.txt" "$rigTmp/b.real" ; ln -s "$rigTmp/b.real" "$rigLiveD/b.txt"
rigOp "$rigTmp/path.link" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a symlink on live is refused and left" "$( grep -c 'PATH REFUSED: myx/p/d/b.txt' "$rigTmp/path.link" ):$( cat "$rigTmp/path.link.rc" ):$( [ -L "$rigLiveD/b.txt" ] && printf kept )" 1:4:kept
if [ "$( uname -s )" = Darwin ] ; then
	rigRename ; printf 'myx/p/d/c.txt\tmyx/p/d/C.txt\n' > "$rigScratch/renames.txt" ; mv "$rigScratch/source/myx/p/e/c.txt" "$rigMineD/C.txt"
	printf 'myx/p/d/b.txt\nmyx/p/d/c.txt\nmyx/p/d/C.txt\n' > "$rigScratch/changed-files.txt" ; cp -p "$rigScratch/changed-files.txt" "$rigScratch/apply-order.txt"
	rigOp "$rigTmp/path.case" apply --repository "$rigRepo" --scratch "$rigScratch"
	rigAssert "a case-only rename is refused on macOS" "$( grep -c 'case-only rename' "$rigTmp/path.case" ):$( cat "$rigTmp/path.case.rc" )" 1:4
fi

echo "-- the lock: an owner file inside it, and given back on any exit --"
rigRename ; MDAT_APPLY_BEFORE_PUT="cat \"$rigWs/.local/temp/live-apply.lock/owner\" > \"$rigTmp/owner.seen\" ; exit 7"
rigOp "$rigTmp/lockexit.out" apply --repository "$rigRepo" --scratch "$rigScratch"
unset MDAT_APPLY_BEFORE_PUT
rigAssert "the owner file names the process and the time" "$( LC_ALL=C grep -c -E '^pid [0-9]+ at [0-9T:Z-]+' "$rigTmp/owner.seen" 2> /dev/null )" 1
rigAssert "an abrupt exit gives the lock back and leaves no staged temp beside live" \
	"$( rigTempLeft ):$( ls "$rigLiveD" | wc -l | LC_ALL=C tr -d ' ' ):$( ls "$rigLiveE" 2> /dev/null | wc -l | LC_ALL=C tr -d ' ' )" 0:3:0

echo "-- a change in another namespace lands, and is read back --"
rigFresh ; rm -rf "$rigRepo/source/nrt" "$rigScratch/source/nrt" "$rigScratch/base/nrt"
mkdir -p "$rigRepo/source/nrt/q" "$rigScratch/base/nrt/q" "$rigScratch/source/nrt/q"
printf 'one\ntwo\n' > "$rigRepo/source/nrt/q/a.sh"
cp -p "$rigRepo/source/nrt/q/a.sh" "$rigScratch/base/nrt/q/a.sh"
printf 'one\nOTHER\n' > "$rigScratch/source/nrt/q/a.sh"
printf 'myx/p/d/a.sh\nmyx/p/d/b.txt\nnrt/q/a.sh\n' > "$rigScratch/changed-files.txt"
cp -p "$rigScratch/changed-files.txt" "$rigScratch/apply-order.txt"
printf 'myx/p\nnrt/q\n' > "$rigScratch/packages.txt"
rigLiveQ="$rigRepo/source/nrt/q"
rigOp "$rigTmp/ns.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "both namespaces are written, and the other one reads back" \
	"$( grep -c 'two MINE' "$rigLiveD/a.sh" ):$( LC_ALL=C grep -c OTHER "$rigLiveQ/a.sh" ):$( grep -c -x -F "put in place (base): nrt/q/a.sh -> $rigLiveQ/a.sh" "$rigTmp/ns.out" ):$( grep -c -x -F "read-back: $rigLiveQ/a.sh, cmp clean against the staged file" "$rigTmp/ns.out" )" 1:1:1:1
rigAssert "the apply ends well" "$( cat "$rigTmp/ns.out.rc" )" 0

echo "-- a file put in place carries the time it landed, never its scratch copy's older one --"
rigFresh ; rm -rf "$rigRepo/source/nrt" "$rigScratch/source/nrt" "$rigScratch/base/nrt"
mkdir -p "$rigRepo/source/nrt/q" "$rigScratch/base/nrt/q" "$rigScratch/source/nrt/q"
printf 'one\n' > "$rigRepo/source/nrt/q/c.sh"
cp -p "$rigRepo/source/nrt/q/c.sh" "$rigScratch/base/nrt/q/c.sh"
printf 'one\nlater\n' > "$rigScratch/source/nrt/q/c.sh"
printf 'new\n' > "$rigScratch/source/nrt/q/d.sh"
touch -t 202601010000 "$rigScratch/source/nrt/q/c.sh" "$rigScratch/source/nrt/q/d.sh"
printf 'nrt/q/c.sh\nnrt/q/d.sh\n' > "$rigScratch/changed-files.txt"
cp -p "$rigScratch/changed-files.txt" "$rigScratch/apply-order.txt"
printf 'nrt/q\n' > "$rigScratch/packages.txt"
: > "$rigTmp/landed.mark"
rigOp "$rigTmp/time.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a changed file and a new one, both staged with an older time, land with the time they landed, so no kept index reads them as unchanged" \
	"$( cat "$rigTmp/time.out.rc" ) $( [ ! "$rigRepo/source/nrt/q/c.sh" -ot "$rigTmp/landed.mark" ] && printf now || printf old ) $( [ ! "$rigRepo/source/nrt/q/d.sh" -ot "$rigTmp/landed.mark" ] && printf now || printf old )" "0 now now"

echo "-- a path the acting member holds no session or task grant for is refused --"
rigOpSession="rig-nogrant"
rigFresh ; rigOp "$rigTmp/nogrant.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "refused, naming the path and the member, and nothing put in place" \
	"$( grep -c -F "GRANT REFUSED: $rigLiveD/a.sh -- $rigActor holds no grant for it" "$rigTmp/nogrant.out" ):$( cat "$rigTmp/nogrant.out.rc" ):$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" )" 1:4:0
rigOpSession=""
rigOp "$rigTmp/granted.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "the control: the same work under the granted session lands" \
	"$( grep -c 'two MINE' "$rigLiveD/a.sh" )$( grep -c 'beta MINE' "$rigLiveD/b.txt" ):$( cat "$rigTmp/granted.out.rc" )" 11:0

echo "-- a refusal of the apply tool names the ask that lifts it --"
rigOpSession="rig-refused"
rigRefusalDir="$rigWs/.local/agents/sessions/$rigOpSession"
rigFresh ; rigOp "$rigTmp/refusal.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigRefusalId="$( LC_ALL=C sed -n 's/^REFUSAL-ID: \(refusal-[0-9a-f-]*\)$/\1/p' "$rigTmp/refusal.out" )" ; rigRefusalId="${rigRefusalId%%$'\n'*}"
rigAssert "one REFUSAL-ID line of a refusal id, on the line after the GRANT REFUSED line" \
	"$( LC_ALL=C grep -c -E '^REFUSAL-ID: refusal-[0-9a-f-]+$' "$rigTmp/refusal.out" ):$( awk '/^GRANT REFUSED:/ { refusedAt = NR ; } /^REFUSAL-ID:/ { print NR - refusedAt ; exit ; }' "$rigTmp/refusal.out" )" 1:1
rigRefusalFile="$rigRefusalDir/$rigRefusalId.md"
rigAssert "a record of that id is in the rig session's store: the member as owner, tool Write, the refused path as target" \
	"$( LC_ALL=C grep -c -x "owner: $rigActor" "$rigRefusalFile" 2> /dev/null ):$( grep -c -x 'tool: Write' "$rigRefusalFile" 2> /dev/null ):$( grep -c -x -F "target: $rigLiveD/a.sh" "$rigRefusalFile" 2> /dev/null )" 1:1:1
rigAssert "the hint lines follow as the file tools print them: the ask by that id, with no HINT: prefix" \
	"$( grep -c -F "Ask for it with RequestPermission refusal_id=$rigRefusalId," "$rigTmp/refusal.out" ):$( grep -c '^HINT:' "$rigTmp/refusal.out" )" 1:0
rigOpSession="rig-refused-plan"
rigRefusalDir="$rigWs/.local/agents/sessions/$rigOpSession"
rigFresh ; rigOp "$rigTmp/refusal.plan" plan --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a plan refusing two paths: both named, one id under each, one record, for the first path" \
	"$( grep -c '^GRANT REFUSED:' "$rigTmp/refusal.plan" ):$( grep -c '^REFUSAL-ID: refusal-' "$rigTmp/refusal.plan" ):$( LC_ALL=C grep '^REFUSAL-ID:' "$rigTmp/refusal.plan" | LC_ALL=C sort -u | wc -l | LC_ALL=C tr -d ' ' ):$( ls "$rigRefusalDir"/refusal-*.md 2> /dev/null | wc -l | LC_ALL=C tr -d ' ' ):$( grep -c -x -F "target: $rigLiveD/a.sh" "$rigRefusalDir"/refusal-*.md 2> /dev/null )" 2:2:1:1:1
rigAssert "and one line says the ask's entries must cover every path listed" \
	"$( grep -c -x -F "The ask for it must cover every path this call lists, this one and the others refused." "$rigTmp/refusal.plan" )" 1
rigAssert "the control: the granted run printed no REFUSAL-ID and refused nothing" \
	"$( grep -c '^REFUSAL-ID' "$rigTmp/granted.out" ):$( grep -c '^GRANT REFUSED:' "$rigTmp/granted.out" )" 0:0
rigOpSession=""

echo "-- the Apply gate reads live with the listed files laid over it, never a stale scratch copy of an unlisted one --"
printf '## Apply gate\n\n- `grep -rl STALE-MARK {root}/d || :`\n' > "$rigTmp/gate.md"
rigFresh ; cp "$rigTmp/gate.md" "$rigRepo/source/myx/p/MAGIC.md"
printf 'clean\n' > "$rigLiveD/c.txt" ; printf 'STALE-MARK\n' > "$rigMineD/c.txt"
rigOp "$rigTmp/stale.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "a stale copy of an untouched file refuses nothing" "$( cat "$rigTmp/stale.out.rc" ):$( grep -c 'two MINE' "$rigLiveD/a.sh" )" 0:1
rigFresh ; cp "$rigTmp/gate.md" "$rigRepo/source/myx/p/MAGIC.md"
printf 'STALE-MARK\n' >> "$rigMineD/b.txt"
rigOp "$rigTmp/listed.out" apply --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "control: the same mark in a listed file refuses" "$( cat "$rigTmp/listed.out.rc" ):$( LC_ALL=C grep -c MINE "$rigLiveD/a.sh" )" 4:0

echo "-- a file at the top of a package is marked and levelled as a file --"
rigFresh ; printf 'top\n' > "$rigRepo/source/myx/p/TOP.md"
rigOp "$rigTmp/toplevel.out" level --repository "$rigRepo" --scratch "$rigScratch"
rigAssert "level copies it" "$( cat "$rigTmp/toplevel.out.rc" ):$( [ -f "$rigScratch/source/myx/p/TOP.md" ] && cat "$rigScratch/source/myx/p/TOP.md" )" 0:top
rigOp "$rigTmp/topmark.out" mark --repository "$rigRepo" --scratch "$rigScratch" myx/p/TOP.md
rigAssert "mark records its base as a file" "$( cat "$rigTmp/topmark.out.rc" ):$( [ -f "$rigScratch/base/myx/p/TOP.md" ] && cat "$rigScratch/base/myx/p/TOP.md" )" 0:top

echo "-- a signal to the group of whoever started a review does not take the review with it --"
rigFresh
printf '%s\n' 'while [ ! -s "$0.group" ] ; do sleep 0.1 ; done' 'kill -TERM -- "-$( cat "$0.group" )" ; sleep 1' 'printf "VERDICT: PASS\n"' > "$rigTmp/killer.sh"
set -m
env -u CLAUDE_CODE_SESSION_ID -u MDAT_SPAWN_SESSION_ID MMDAPP="$rigWs" MDAT_APPLY_REVIEW_STUB="$rigTmp/killer.sh" \
	"$BASH" "$rigFn" --apply-tool review --repository "$rigRepo" --scratch "$rigScratch" > "$rigTmp/group.out" 2>&1 &
rigGatePid=$!
set +m
[ "$( ps -o pgid= -p "$rigGatePid" | LC_ALL=C tr -d ' ' )" = "$rigGatePid" ] || rigRefuse "the review did not start in a group of its own"
printf '%s\n' "$rigGatePid" > "$rigTmp/killer.sh.group"
rigGateRc=0 ; wait "$rigGatePid" 2> /dev/null || rigGateRc=$?
rigWaited=0
while ! grep -q '^VERDICT: ' "$rigScratch/review.txt" 2> /dev/null && [ "$rigWaited" -lt 50 ] ; do sleep 0.1 ; rigWaited=$(( rigWaited + 1 )) ; done
rigAssert "the signal reached the starter" "$rigGateRc" 143
rigAssert "and the review still wrote its verdict" "$( tail -n 1 "$rigScratch/review.txt" 2> /dev/null )" "VERDICT: PASS"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ APPLY TOOL CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'APPLY_TOOL: OK (%d assertions, offline, throwaway rig)\n' "$rigPassCount"
