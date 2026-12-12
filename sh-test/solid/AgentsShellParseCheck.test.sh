#!/usr/bin/env bash
## AgentsShellParseCheck.test.sh -- the gate that refuses a shell, awk or python file which does not parse.
##
## WHY. A file whose text the shell cannot parse is delivered, and it fails as a syntax error at its first run. The
## rules meant to stop that -- reference/code-craft.md and reference/shell.md -- reach a builder's reading, and no
## check ran a parser over the tree. The apply tool parses a file it has just written and stops that run, but only
## after the file has landed, and only for the files of that one apply.
##
## WHAT IT HOLDS.
##   1. the control that makes the reading a reading: one planted break, named by its own path with the parser's own
##      message and the line it sits on
##   2. the control the other way: that same file, repaired, reads clean
##   3. the tree as it stands: every shell, awk and python file parses under the tool its own standard names
##   4. `bash -n` is blind to a backtick pair inside a double-quoted string: the control that stops 3 being a blanket
##      pass, with the passing case beside it
##   5. that fault in the tree as it stands, each phrase judged by the shell itself
##
## THE STANDARD. `bash -n` for every `.sh` and `.include` of sh-lib, sh-scripts and sh-test: the entry points are
## bash, and an include is read by whatever sources it, which here is always one of them. `awk -f` for `.awk`, which
## has no parse mode, so only a message naming a syntax fault is a break (reference/shell.md,
## `awk-has-no-syntax-check`). `ast.parse` for `.py`, which writes no bytecode beside the file.
##
## COST. One parser process a file, which is the floor: `bash -n` reads only its first operand, so a batch of
## operands would pass over every file after the first. A bounded pool of eight background parsers was measured at
## 65 s against 39 s serial on this tree, so the plain loop stays. The controls parse one planted file each, never
## the tree again.
##
## Offline: it writes nothing but its own rig, and reads only the package it sits in.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPkg="$MDLT_ORIGIN/myx/myx.distro-agents"
rigScan="$rigPkg/sh-test/solid/AgentsShellBacktickScan.awk"
rigRefuse(){ ## why -- a rig that could not reach its subject never reaches a PASS line, which reads like a result
	echo "⛔ ERROR: AgentsShellParseCheck: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -d "$rigPkg/sh-lib" ] || rigRefuse "the package is not at the origin this workspace resolves: $rigPkg"
[ -f "$rigScan" ] || rigRefuse "the backtick scan is missing: $rigScan"
. "$rigPkg/sh-test/check-fixtures/rig-temp.include.sh" || rigRefuse "the rig's own folder maker is missing"
rigTmp="$( rigTempDir AgentsShellParseCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
LC_ALL=C ; export LC_ALL

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## The subjects of a tree, by a glob over its three folders, so a file added or moved is still read.
rigSubjects(){ ## the tree root -- its subjects, one a line by their path under that root
	( cd "$1" || exit 1
		find sh-lib sh-scripts sh-test -type f \( -name '*.sh' -o -name '*.include' -o -name '*.awk' -o -name '*.py' \) -print 2>/dev/null
	) | LC_ALL=C sort
}

## One row a break: `<file> TAB <the parser's own message>`.
rigParse(){ ## the tree root, its subject list -- its breaks
	( cd "$1" || exit 1
		while IFS= read -r rigRel ; do
			case "$rigRel" in
				*.awk)
					rigMsg="$( LC_ALL=C awk -f "$rigRel" /dev/null 2>&1 >/dev/null )"
					case "$rigMsg" in
						*"syntax error"*|*"illegal statement"*|*"unexpected"*) printf '%s\t%s\n' "$rigRel" "$( printf '%s' "$rigMsg" | head -1 )" ;;
					esac ;;
				*.py)
					rigMsg="$( python3 -B -c 'import ast, sys ; ast.parse( open( sys.argv[1], "rb" ).read(), sys.argv[1] )' "$rigRel" 2>&1 )" \
						&& continue
					printf '%s\t%s\n' "$rigRel" "$( printf '%s' "$rigMsg" | tail -1 )" ;;
				*)
					rigMsg="$( bash -n "$rigRel" 2>&1 )" || printf '%s\t%s\n' "$rigRel" "$( printf '%s' "$rigMsg" | head -1 )" ;;
			esac
		done < "$2"
	)
}

rigSubjects "$rigPkg" > "$rigTmp/subjects"
rigSubjectCount="$( grep -c . "$rigTmp/subjects" || : )"
rigAssert "the tree offers files to parse" "$(( rigSubjectCount > 0 ? 1 : 0 ))" 1

echo "-- 1. the control: one planted break is named, with the parser's own message --"
rigPlanted="$rigTmp/planted"
mkdir -p "$rigPlanted/sh-lib" || rigRefuse "the control's folder could not be made"
printf '#!/usr/bin/env bash\necho fine\n\t;;\necho after\n' > "$rigPlanted/sh-lib/zzz-parse-check.include"
printf 'sh-lib/zzz-parse-check.include\n' > "$rigTmp/planted.subjects"
rigBroken="$( rigParse "$rigPlanted" "$rigTmp/planted.subjects" )"
rigAssert "the planted break is one row" "$( printf '%s' "$rigBroken" | grep -c . || : )" 1
rigAssert "it is named by its own path" "$( printf '%s\n' "$rigBroken" | cut -f1 )" "sh-lib/zzz-parse-check.include"
rigAssert "the parser's own message names the syntax fault" "$( printf '%s\n' "$rigBroken" | grep -c 'syntax error' || : )" 1
rigAssert "and names the line the break sits on" "$( printf '%s\n' "$rigBroken" | grep -c 'line 3' || : )" 1

echo "-- 2. the control the other way: that same file, repaired, reads clean --"
printf '#!/usr/bin/env bash\necho fine\necho repaired\necho after\n' > "$rigPlanted/sh-lib/zzz-parse-check.include"
rigFixed="$( rigParse "$rigPlanted" "$rigTmp/planted.subjects" )"
rigAssert "no break is named on the repaired file" "$( printf '%s' "$rigFixed" | grep -c . || : )" 0

echo "-- 3. the tree as it stands: every shell, awk and python file parses --"
rigTree="$( rigParse "$rigPkg" "$rigTmp/subjects" )"
rigAssert "no file of the tree fails its own parser" "$( printf '%s' "$rigTree" | grep -c . || : )" 0
[ -z "$rigTree" ] || printf '%s\n' "$rigTree" | sed 's/^/        break: /'

echo "-- 4. bash -n is blind to a backtick pair inside a double-quoted string --"
printf '#!/usr/bin/env bash\necho "names it as `%s` here"\n' 'workspace: <name>' > "$rigTmp/blind.sh"
bash -n "$rigTmp/blind.sh" 2>/dev/null ; rigAssert "the parser accepts that line" "$?" 0
rigAssert "the shell refuses it the moment it runs" "$( bash "$rigTmp/blind.sh" 2>&1 >/dev/null | grep -c 'syntax error' || : )" 1
printf '#!/usr/bin/env bash\necho "names it as `printf x` here"\n' > "$rigTmp/as-command.sh"
rigAssert "a phrase that is a command is told apart: it runs silently" "$( bash "$rigTmp/as-command.sh" 2>&1 >/dev/null | grep -c . || : )" 0

echo "-- 5. that fault in the tree as it stands, each phrase judged by the shell itself --"
( cd "$rigPkg" && LC_ALL=C awk -f "$rigScan" $( cat "$rigTmp/subjects" ) ) > "$rigTmp/phrases" 2> "$rigTmp/phrases.err"
rigAssert "the scan itself ends without a message" "$( grep -c . "$rigTmp/phrases.err" || : )" 0
printf '        backtick phrases inside double quotes: %s\n' "$( grep -c . "$rigTmp/phrases" || : )"
: > "$rigTmp/backtick.breaks"
while IFS=$'\t' read -r rigFile rigLine rigPhrase ; do
	[ -n "$rigPhrase" ] || continue
	printf 'true\n%s\n' "$rigPhrase" > "$rigTmp/phrase.sh"
	bash -n "$rigTmp/phrase.sh" 2> "$rigTmp/phrase.err" && continue
	printf '%s:%s\t%s\t%s\n' "$rigFile" "$rigLine" "$( head -1 "$rigTmp/phrase.err" | sed 's#.*: line 2: ##' )" "$rigPhrase" >> "$rigTmp/backtick.breaks"
done < "$rigTmp/phrases"
rigAssert "no backticked phrase inside a double-quoted string is refused by the shell" "$( grep -c . "$rigTmp/backtick.breaks" || : )" 0
if [ -s "$rigTmp/backtick.breaks" ] ; then
	while IFS=$'\t' read -r rigAt rigWhy rigText ; do
		printf '        break: %s -- %s [%s]\n' "$rigAt" "$rigWhy" "$rigText" >&2
	done < "$rigTmp/backtick.breaks"
fi

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SHELL PARSE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	echo "  warn: a file the shell, awk or python cannot parse is delivered and fails at its first run" >&2
	echo "  fix:  repair the file and line this run names -- never the assertion" >&2
	exit 1
fi
printf 'SHELL_PARSE_CHECK: OK (%s assertions, %s subjects parsed, offline)\n' "$rigPassCount" "$rigSubjectCount"
