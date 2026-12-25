#!/usr/bin/env bash
## Behavioural check on the one parse of a `participants:` value: the plain comma line, the plain space line
## and the annotated line name the same members, and a word inside a parenthetical names no member.
## Held: the shell predicate, its awk counterpart, the gate and the empty value. Offline: a rig tree only.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigRefuse(){ echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1 ; }
[ -d "$rigPackage/sh-lib" ] || rigRefuse "no package at the origin: $rigPackage"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
. "$rigPackage/sh-test/check-fixtures/rig-control-threads.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsParticipantsParseCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws" rigHome="$rigTmp/home" rigMembers="$rigTmp/members"
mkdir -p "$rigWs/.local" "$rigHome" "$rigMembers"
[ "$rigWs" != "${MMDAPP%/}" ] || rigRefuse "the rig workspace is the real one"
for rigName in keeper-myx magic-developer magic-devops ; do
	mkdir -p "$rigMembers/$rigName"
	printf 'rig\n' > "$rigMembers/$rigName/$rigName.basic.md"
done

rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## One call in the rig's own environment: no variable of this session reaches the code under test.
rigShell(){ ## script, its arguments...
	( cd "$rigWs" && env -i HOME="$rigHome" USER=rigacct PATH="/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" \
		MDLT_ORIGIN="$rigOrigin" MDLT_OPTION="--run-from-path $rigOrigin" MDAT_SKILLSET_ROOT="$rigMembers" \
		bash -c "$1" rig "${@:2}" ) 2> /dev/null
}
## The members the shell parse answers for one value.
rigMembers(){ ## participants value
	rigShell '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.Participants.decl.include"
		AgentsToolsParticipantsInto rigNames "$1" ; printf "%s" "$rigNames"' "$1"
}
## The members the gate prints for one value.
rigGate(){ ## participants value
	rigShell '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.Participants.decl.include"
		AgentsToolsParticipants "$1"' "$1"
}
## The shell predicate's own status for value and member.
rigHas(){ ## participants value, member
	rigShell '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsTools.Participants.decl.include"
		AgentsToolsParticipantsHas "$1" "$2" ; printf "%s" "$?"' "$1" "$2"
}
## The awk predicate's own answer for value and member.
rigAwkHas(){ ## participants value, member
	rigShell 'PARTICIPANTS_VALUE="$1" PARTICIPANTS_MEMBER="$2" LC_ALL=C awk -v parseMode=has \
		-f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsParticipantsParse.awk" < /dev/null' "$1" "$2"
}
## The awk parse's members for one value.
rigAwkMembers(){ ## participants value
	rigShell 'PARTICIPANTS_VALUE="$1" LC_ALL=C awk -v parseMode=members \
		-f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/board/AgentsParticipantsParse.awk" < /dev/null' "$1"
}

rigAnnotated='keeper-myx (lead, sole editor), magic-developer (mandatory language-craft consult)'
rigComma='keeper-myx, magic-developer'
rigSpace='keeper-myx magic-developer'

echo "-- 1. one parse reads both forms to the same members --"
rigAssert "the annotated line names its two members"          "$( rigMembers "$rigAnnotated" )" "keeper-myx magic-developer"
rigAssert "the plain comma line names the same two members"   "$( rigMembers "$rigComma" )" "keeper-myx magic-developer"
rigAssert "the plain space line names the same two members"   "$( rigMembers "$rigSpace" )" "keeper-myx magic-developer"
rigAssert "the gate prints the same members"                  "$( rigGate "$rigAnnotated" )" "keeper-myx magic-developer"
rigAssert "the awk parse gives the same members"              "$( rigAwkMembers "$rigAnnotated" )" "keeper-myx magic-developer"
rigAssert "an empty value names nobody"                       "$( rigMembers '' )" ""

echo "-- 2. the members answer, and no annotation word does --"
rigAssert "the annotated line names keeper-myx"               "$( rigHas "$rigAnnotated" keeper-myx )" 0
rigAssert "the annotated line names magic-developer"          "$( rigHas "$rigAnnotated" magic-developer )" 0
rigAssert "a member absent from it is refused (control)"      "$( rigHas "$rigAnnotated" magic-devops )" 1
rigAssert "the plain comma line names magic-developer"        "$( rigHas "$rigComma" magic-developer )" 0
rigAssert "the plain space line names keeper-myx"             "$( rigHas "$rigSpace" keeper-myx )" 0
rigAssert "a word of the first parenthetical is no member"    "$( rigHas "$rigAnnotated" lead )" 1
rigAssert "a word of the second parenthetical is no member"   "$( rigHas "$rigAnnotated" consult )" 1
rigAssert "the trimmed tail of the parenthetical is no member" "$( rigHas "$rigAnnotated" 'editor)' )" 1
rigAssert "the awk predicate names magic-developer"           "$( rigAwkHas "$rigAnnotated" magic-developer )" 1
rigAssert "the awk predicate refuses a parenthetical word"    "$( rigAwkHas "$rigAnnotated" lead )" 0
rigAssert "a comma inside the parenthetical never splits"     "$( rigMembers 'keeper-myx (lead, sole editor)' )" "keeper-myx"

echo "-- 3. the files under test parse --"
rigBroken=""
bash -n "$rigPackage/sh-lib/board/AgentsTools.Participants.decl.include" || rigBroken="include"
LC_ALL=C awk -f "$rigPackage/sh-lib/board/AgentsParticipantsParse.awk" < /dev/null > /dev/null 2>&1 || rigBroken="${rigBroken:+$rigBroken }awk"
rigAssert "the parse files parse, so a green here reads about behaviour" "${rigBroken:-ok}" "ok"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PARTICIPANTS PARSE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PARTICIPANTS_PARSE: OK (%d assertions, offline)\n' "$rigPassCount"
