#!/usr/bin/env bash
## Behavioural check: the team's tool floor is declared once, in the tooling origin's project.inf, and read from there
## alone. The seat is the `magic-team:permissions:workspace:*:allow-tool:*:<tool>` rows of
## `$MDLT_ORIGIN/myx/myx.distro-agents/project.inf`, read by AgentsToolsPermissionOriginFloorTools.
##   1. the seat names exactly the tools the origin's project.inf declares;
##   2. control: an origin whose declares drop one tool is reported, by name;
##   3. control: an origin whose declares add one tool is reported, by name;
##   4. the seat is read from the origin alone: with a source origin, never from an installed copy under `.local`;
##   5. a floor that reads empty fails the read, said, and a full one does not;
##   6. with an installed origin, `<workspace>/.local`, the seat is the installed package's, whatever the workspace's own
##      `source/` holds: a source without the tooling package takes nothing from the floor.
## Offline: every workspace here is a folder of this rig's own.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigHoldsInclude="$rigOrigin/myx/myx.distro-agents/sh-lib/grants/AgentsTools.PermissionHolds.decl.include"
rigOriginInf="$rigOrigin/myx/myx.distro-agents/project.inf"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHoldsInclude" ] || rigRefuse "the holds model is not at the origin this workspace resolves: $rigHoldsInclude"
[ -f "$rigOriginInf" ] || rigRefuse "the origin package declares no project.inf: $rigOriginInf"

. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-distro-workspace.include.sh" || exit 1

. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPermissionFloorSeatsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
## The distro's own commands are reached through myx.common, as every rig of sh-test offers them.
PATH="$( rigDistroPath )" || rigRefuse "no myx.common on PATH, which the distro declares read needs" ; export PATH

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## The declared seat of a Declares block on stdin, one tool a line, sorted.
rigDeclaredSeat(){
	sed -n 's/^[[:space:]]*magic-team:permissions:workspace:\*:allow-tool:\*:\([^ ]*\) \\$/\1/p' | LC_ALL=C sort -u
}
## The origin seat as the code reads it, for a given workspace, one tool a line, sorted.
rigOriginSeat(){ ## workspace holding the tooling origin, its origin folder (default source)
	( export MMDAPP="$1" MDLT_ORIGIN="$1/${2:-source}"
	  bash -c '. "$1" ; AgentsToolsPermissionOriginFloorTools ; printf "%s" "$agentsPermissionOriginFloorTools"' _ "$rigHoldsInclude" 2>/dev/null ) \
		| LC_ALL=C tr -s ' ' '\n' | LC_ALL=C grep . | LC_ALL=C sort -u
}
## What the seat read from a workspace names that the origin's project.inf does not, then what the project.inf names that
## the seat does not: two lines, each a space-separated list or empty.
rigDisagreement(){ ## workspace holding the tooling origin
	local originsSeat declaredSeat
	originsSeat="$( rigOriginSeat "$1" )"
	declaredSeat="$( rigDeclaredSeat < "$rigOriginInf" )"
	printf '%s\n%s\n' \
		"$( LC_ALL=C comm -23 <( printf '%s\n' "$originsSeat" ) <( printf '%s\n' "$declaredSeat" ) | LC_ALL=C tr '\n' ' ' | sed 's/ *$//' )" \
		"$( LC_ALL=C comm -13 <( printf '%s\n' "$originsSeat" ) <( printf '%s\n' "$declaredSeat" ) | LC_ALL=C tr '\n' ' ' | sed 's/ *$//' )"
}
## The Declares block of a project.inf, as a project of the rig carries it.
rigDeclares(){ ## project.inf path
	LC_ALL=C awk '/^Declares:/ { inBlock = 1 ; } inBlock && !/^Declares:/ && /^[A-Za-z]+:/ { exit ; } inBlock { print ; }' "$1"
}
## A workspace of this rig whose one source project is the tooling package, over the declares given:
## what the distro door reads, and nothing else of the workspace. Nothing is installed under its
## `.local`, so a row there is the case 4 subject alone.
rigWorkspace(){ ## case name, declares block
	local rigWs="$rigTmp/$1"
	mkdir -p "$rigWs/source/myx/myx.distro-agents" || return 1
	printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf" || return 1
	printf 'Name: myx.distro-agents\n%s\n' "$2" > "$rigWs/source/myx/myx.distro-agents/project.inf" || return 1
	printf '%s' "$rigWs"
}

echo "-- 1. the seat names exactly the declared tools --"
rigOriginWs="$( rigWorkspace origin "$( rigDeclares "$rigOriginInf" )" )" || rigRefuse "the origin's workspace could not be made"
rigAssert "nothing the seat names is missing from the project.inf" "$( rigDisagreement "$rigOriginWs" | head -1 )" ""
rigAssert "and nothing the project.inf names is missing from the seat" "$( rigDisagreement "$rigOriginWs" | tail -1 )" ""
rigAssert "control: the instrument sees a full seat, not two empty ones" "$( rigDeclaredSeat < "$rigOriginInf" | grep -c . ):$( rigOriginSeat "$rigOriginWs" | grep -c . )" "$( rigDeclaredSeat < "$rigOriginInf" | grep -c . ):$( rigDeclaredSeat < "$rigOriginInf" | grep -c . )"
rigAssert "control: the declared seat is not empty" "$( [ "$( rigDeclaredSeat < "$rigOriginInf" | grep -c . )" -gt 0 ] && printf full || printf empty )" "full"

echo "-- 2. control: a workspace whose declares drop a tool is reported by name --"
rigDropped="$( rigWorkspace dropped "$( rigDeclares "$rigOriginInf" | awk '!/:Wait \\$/ { print ; }' )" )" || rigRefuse "the dropped tool's workspace could not be made"
rigAssert "the tool the origin no longer names is reported" "$( rigDisagreement "$rigDropped" | head -1 )" ""
rigAssert "and it is the one that was dropped" "$( rigDisagreement "$rigDropped" | tail -1 )" "Wait"

echo "-- 3. control: a workspace whose declares add a tool is reported by name --"
rigAdded="$( rigWorkspace added "$( rigDeclares "$rigOriginInf" | awk '{ print ; } /allow-tool:[*]:Skill \\$/ { print "\tmagic-team:permissions:workspace:*:allow-tool:*:RigExtraFloorTool \\" ; }' )" )" || rigRefuse "the added tool's workspace could not be made"
rigAssert "a tool the origin names and the code does not is reported" "$( rigDisagreement "$rigAdded" | head -1 )" "RigExtraFloorTool"
rigAssert "and nothing is reported the other way" "$( rigDisagreement "$rigAdded" | tail -1 )" ""

echo "-- 4. with a source origin the installed copy under .local is not read --"
mkdir -p "$rigOriginWs/.local/myx/myx.distro-agents" || rigRefuse "the installed copy's folder could not be made"
printf 'Name: myx.distro-agents\n%s\n' "$( rigDeclares "$rigOriginInf" | awk '{ print ; } /allow-tool:[*]:Skill \\$/ { print "\tmagic-team:permissions:workspace:*:allow-tool:*:RigLocalOnlyTool \\" ; }' )" > "$rigOriginWs/.local/myx/myx.distro-agents/project.inf" || rigRefuse "the installed copy could not be written"
rigAssert "a row only an installed copy holds is not a floor tool" "$( rigOriginSeat "$rigOriginWs" | grep -c 'RigLocalOnlyTool' )" "0"

echo "-- 5. a floor that reads empty fails the read, and a full one does not --"
rigEmpty="$( rigWorkspace empty "$( rigDeclares "$rigOriginInf" | awk '!/allow-tool:[*]:/ { print ; }' )" )" || rigRefuse "the empty floor's workspace could not be made"
rigRead(){ ## workspace -- "<the reader's rc>:<how many lines of stderr say the floor was not read>"
	local readRc=0 readErr
	readErr="$( export MMDAPP="$1" MDLT_ORIGIN="$1/source" ; bash -c '. "$1" ; AgentsToolsPermissionOriginFloorTools' _ "$rigHoldsInclude" 2>&1 > /dev/null )" || readRc=$?
	printf '%s:%s' "$readRc" "$( printf '%s\n' "$readErr" | grep -c 'team floor tools were not read' )"
}
rigAssert "a workspace whose declares name no floor tool: rc 1 and it says so" "$( rigRead "$rigEmpty" )" "1:1"
rigAssert "control: the full floor: rc 0 and nothing said" "$( rigRead "$rigOriginWs" )" "0:0"

echo "-- 6. an installed origin reads its own floor, whatever the workspace's source holds --"
## The rig's shape: the tooling is installed under .local, and source/ holds projects without the tooling package.
rigInstalled="$rigTmp/installed"
mkdir -p "$rigInstalled/.local/myx/myx.distro-agents" "$rigInstalled/source/myx/rig.other" || rigRefuse "the installed rig could not be made"
for rigPackageName in myx.distro-.local myx.distro-system myx.distro-source myx.distro-agents/sh-lib ; do
	rigCopyTree "$rigOrigin/myx/$rigPackageName" "$rigInstalled/.local/myx/$rigPackageName" || rigRefuse "the rig's copy of $rigPackageName could not be made"
done
printf 'Name: myx.distro-agents\n%s\n' "$( rigDeclares "$rigOriginInf" )" > "$rigInstalled/.local/myx/myx.distro-agents/project.inf" || rigRefuse "the installed package's project.inf could not be written"
printf 'Name: myx\n' > "$rigInstalled/source/myx/repository.inf"
printf 'Name: rig.other\n' > "$rigInstalled/source/myx/rig.other/project.inf"
rigAssert "the installed origin's floor is read in full" "$( rigOriginSeat "$rigInstalled" .local | grep -c . )" "$( rigDeclaredSeat < "$rigOriginInf" | grep -c . )"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PERMISSION FLOOR SEATS CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	echo "  warn: the tool floor read from the declares differs from what the origin's project.inf declares" >&2
	echo "  fix:  the declares of the origin's project.inf, or the reader -- never the assertion" >&2
	exit 1
fi
printf 'PERMISSION_FLOOR_SEATS: OK (%d assertions, offline)\n' "$rigPassCount"
