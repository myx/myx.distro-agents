#!/usr/bin/env bash
## AgentsMagicSectionUpsertCheck -- the one write to a MAGIC.md, by section (DistroAgentsKnowledge.fn.sh
## --magic-section-upsert, AgentsTools.InternOpMagicSection.exec.include; epic S10.23).
## Guards: an existing section's body is replaced and every other line of the file stays; a section the file has
## not is added at its end; the file's mode is kept; a project folder with no MAGIC.md gets it with the standard
## title and intro; a path that names no MAGIC.md, a link, a missing file outside a project, a body with a `## `
## line, an empty body and a missing --section are each refused with nothing written. A 20 KB body
## lands inside 5 s with every other line byte-identical.
## Red: a write that touches another section fails `the other sections stand`; a body with a heading accepted fails `a body that opens a section is refused`.
## Offline: a temp folder of this check alone, removed at its end; nothing is requested.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsKnowledge.fn.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMagicSectionUpsertCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigOp(){ ## arguments -- stdout, with stderr in rig.err and rc in rig.rc
	( cd "$rigTmp" && bash "$rigFn" "$@" ) > "$rigTmp/rig.out" 2> "$rigTmp/rig.err" ; printf '%s' "$?" > "$rigTmp/rig.rc" ; cat "$rigTmp/rig.out"
}
rigMagic="$rigTmp/proj/MAGIC.md"
mkdir -p "$rigTmp/proj"
printf '# rig project\n\nThe title paragraph.\n\n## Purpose\n\nOld purpose line one.\nOld purpose line two.\n\n## Layout\n\n- a folder\n' > "$rigMagic"
chmod 640 "$rigMagic"

echo "-- 1. an existing section's body is replaced, the rest stands --"
rigAssert "the update is said"                   "$( rigOp --magic-section-upsert "$rigMagic" --section Purpose --text 'New purpose.' )" "MAGIC-SECTION: updated Purpose in $rigMagic"
rigAssert "the new body stands under its heading" "$( awk '/^## Purpose$/ { inPurpose = 1 ; next ; } /^## / { inPurpose = 0 ; } inPurpose && NF' "$rigMagic" | LC_ALL=C tr '\n' '|' )" "New purpose.|"
rigAssert "the other sections stand"             "$( grep -c -x -e '# rig project' -e 'The title paragraph.' -e '## Layout' -e '- a folder' "$rigMagic" ):$( grep -c 'Old purpose' "$rigMagic" )" "4:0"
rigAssert "the mode is kept"                     "$( LC_ALL=C stat -f '%Lp' "$rigMagic" 2> /dev/null || LC_ALL=C stat -c '%a' "$rigMagic" )" "640"

echo "-- 1b. a 20 KB body lands, and the rest of the file is byte-identical --"
rigLongFile="$rigTmp/long/MAGIC.md" ; mkdir -p "$rigTmp/long"
printf '# rig project\n\n## First\n\nfirst body line.\n\n## Purpose\n\nold body line.\n\n## Last\n\nlast body line.\n' > "$rigLongFile"
rigLongBody="$( rigLongAt=1 ; while [ "$rigLongAt" -le 256 ] ; do printf 'long body line %04d %s\n' "$rigLongAt" 0123456789012345678901234567890123456789012345678901234567890123 ; rigLongAt=$(( rigLongAt + 1 )) ; done )"
rigAsidePurpose(){ LC_ALL=C awk '/^## / { inPurpose = ( $0 == "## Purpose" ) ; } ! inPurpose { print ; }' "$1" ; }
rigLongRest="$( rigAsidePurpose "$rigLongFile" )"
rigLongStart=$SECONDS
rigAssert "a body of 20 KB or more is written whole" "$( [ "${#rigLongBody}" -ge 20480 ] && printf yes || printf no ):$( rigOp --magic-section-upsert "$rigLongFile" --section Purpose --text "$rigLongBody" )" "yes:MAGIC-SECTION: updated Purpose in $rigLongFile"
rigAssert "every body line stands under its heading" "$( LC_ALL=C awk '/^## Purpose$/ { inPurpose = 1 ; next ; } /^## / { inPurpose = 0 ; } inPurpose && NF { bodyLines++ ; } END { print bodyLines + 0 ; }' "$rigLongFile" )" "256"
rigAssert "the rest of the file is byte-identical" "$( rigAsidePurpose "$rigLongFile" )" "$rigLongRest"
rigAssert "the long body lands inside 5 s"       "$( [ "$(( SECONDS - rigLongStart ))" -lt 5 ] && printf yes || printf no )" "yes"

echo "-- 2. a section the file has not is added at the end, from stdin --"
rigAssert "the add is said"                      "$( printf 'Run the checks.\nThen hand back.\n' | rigOp --magic-section-upsert "$rigMagic" --section 'How to work' --from-stdin )" "MAGIC-SECTION: added How to work in $rigMagic"
rigAssert "it stands last, whole"                "$( tail -n 4 "$rigMagic" | LC_ALL=C tr '\n' '|' )" "## How to work||Run the checks.|Then hand back.|"
rigAssert "the earlier sections stand"           "$( grep -c -x -e '## Purpose' -e 'New purpose.' -e '## Layout' -e '- a folder' "$rigMagic" )" "4"

echo "-- 2b. a heading naming what a package scope holds is a section --"
mkdir -p "$rigTmp/feature"
printf '# rig feature\n\n## What the feature holds\n\nOld feature body.\n' > "$rigTmp/feature/MAGIC.md"
rigAssert "a package-scope heading is accepted and updated" "$( rigOp --magic-section-upsert "$rigTmp/feature/MAGIC.md" --section 'What the feature holds' --text 'New feature body.' )" "MAGIC-SECTION: updated What the feature holds in $rigTmp/feature/MAGIC.md"

echo "-- 2c. a project with no MAGIC.md gets one with the standard opening and the section --"
mkdir -p "$rigTmp/fresh"
printf 'Name: rig-new-project\n' > "$rigTmp/fresh/project.inf"
rigAssert "the creation and the add are said" "$( rigOp --magic-section-upsert "$rigTmp/fresh/MAGIC.md" --section 'What the project holds' --text 'New project body.' )" "MAGIC-SECTION: added What the project holds in $rigTmp/fresh/MAGIC.md"
rigAssert "the new file starts with the standard title and one intro line" "$( head -n 3 "$rigTmp/fresh/MAGIC.md" | LC_ALL=C tr '\n' '|' )" "# MAGIC.md — rig-new-project||Maintainer notes for this package: what matters when you change the code, and that the code, the help and the docs do not readily tell you. Each entry has a name to cite and states what holds now.|"
rigAssert "the section and its body follow" "$( tail -n 4 "$rigTmp/fresh/MAGIC.md" | LC_ALL=C tr '\n' '|' )" "|## What the project holds||New project body.|"
rigAssert "the new project folder holds only its files" "$( LC_ALL=C ls "$rigTmp/fresh" | LC_ALL=C tr '\n' ' ' )" "MAGIC.md project.inf "
mkdir -p "$rigTmp/freshbad"
printf 'Name: rig-bad-project\n' > "$rigTmp/freshbad/project.inf"
rigOp --magic-section-upsert "$rigTmp/freshbad/MAGIC.md" --section Purpose --text $'Text\n## Another\nmore' > /dev/null
rigAssert "a refused creation leaves no MAGIC.md" "$( cat "$rigTmp/rig.rc" ):$( grep -c 'opens a section' "$rigTmp/rig.err" ):$( [ -e "$rigTmp/freshbad/MAGIC.md" ] && printf made || printf none )" "1:1:none"

echo "-- 2d. a missing MAGIC.md outside a project is still refused --"
mkdir -p "$rigTmp/plain"
rigOp --magic-section-upsert "$rigTmp/plain/MAGIC.md" --section Purpose --text x > /dev/null
rigAssert "a folder without project.inf still refuses and writes nothing" "$( cat "$rigTmp/rig.rc" ):$( grep -c 'no such file' "$rigTmp/rig.err" ):$( [ -e "$rigTmp/plain/MAGIC.md" ] && printf made || printf none )" "1:1:none"

echo "-- 3. refusals write nothing --"
rigBefore="$( cat "$rigMagic" )"
rigOp --magic-section-upsert "$rigTmp/proj/README.md" --section Purpose --text x > /dev/null
rigAssert "a path that names no MAGIC.md"        "$( cat "$rigTmp/rig.rc" ):$( grep -c 'names no MAGIC.md' "$rigTmp/rig.err" )" "1:1"
rigOp --magic-section-upsert "$rigTmp/none/MAGIC.md" --section Purpose --text x > /dev/null
rigAssert "a missing file"                       "$( cat "$rigTmp/rig.rc" ):$( grep -c 'no such file' "$rigTmp/rig.err" )" "1:1"
rigOp --magic-section-upsert "$rigMagic" --section 'sh-lib/wait/AgentsTools.MemberWait.decl.include' --text x > /dev/null
rigAssert "a section named after a source file"  "$( cat "$rigTmp/rig.rc" ):$( grep -c 'no section for one source file' "$rigTmp/rig.err" )" "1:1"
rigOp --magic-section-upsert "$rigMagic" --section 'What AgentsSomeCheck holds' --text x > /dev/null
rigAssert "a section named after a check"        "$( cat "$rigTmp/rig.rc" ):$( grep -c 'no section for one source file' "$rigTmp/rig.err" )" "1:1"
ln -s "$rigMagic" "$rigTmp/link.MAGIC.md" 2> /dev/null ; mkdir -p "$rigTmp/linked" ; ln -s "$rigMagic" "$rigTmp/linked/MAGIC.md"
rigOp --magic-section-upsert "$rigTmp/linked/MAGIC.md" --section Purpose --text x > /dev/null
rigAssert "a link"                               "$( cat "$rigTmp/rig.rc" ):$( grep -c 'is a link' "$rigTmp/rig.err" )" "1:1"
rigOp --magic-section-upsert "$rigMagic" --section Purpose --text $'Text\n## Another\nmore' > /dev/null
rigAssert "a body that opens a section is refused" "$( cat "$rigTmp/rig.rc" ):$( grep -c 'opens a section' "$rigTmp/rig.err" )" "1:1"
rigOp --magic-section-upsert "$rigMagic" --section Purpose --text '   ' > /dev/null
rigAssert "an empty body"                        "$( cat "$rigTmp/rig.rc" ):$( grep -c 'body is empty' "$rigTmp/rig.err" )" "1:1"
rigOp --magic-section-upsert "$rigMagic" --text x > /dev/null
rigAssert "no --section"                         "$( cat "$rigTmp/rig.rc" ):$( grep -c 'syntax is' "$rigTmp/rig.err" )" "1:1"
rigOp --magic-section-upsert "$rigMagic" --section 'rig project' --text x > /dev/null
rigAssert "a heading the file holds as its level-1 title is refused, never added as a second section" "$( cat "$rigTmp/rig.rc" ):$( awk '/level-1 heading/ { refusalCount++ ; } END { print refusalCount + 0 ; }' "$rigTmp/rig.err" )" "1:1"
rigAssert "and the file is as it was"            "$( [ "$( cat "$rigMagic" )" = "$rigBefore" ] && printf same || printf changed )" same
rigAssert "no temp is left beside it"            "$( ls "$rigTmp/proj" | LC_ALL=C tr '\n' ' ' )" "MAGIC.md "

echo "-- 3b. a level-1 heading below the title is a stray, and is written as the section it should be --"
rigStray="$rigTmp/stray/MAGIC.md"
mkdir -p "$rigTmp/stray"
printf '# rig project\n\n## First\n\nfirst body\n\n# Stray part\n\nold stray body\n\n## Last\n\nlast body\n' > "$rigStray"
rigAssert "the repair is said"                   "$( rigOp --magic-section-upsert "$rigStray" --section 'Stray part' --text 'new stray body' )" "MAGIC-SECTION: updated Stray part in $rigStray (its level-1 heading is now a section)"
rigAssert "the stray is a section with the new body, and every other line stands" "$( LC_ALL=C tr '\n' '|' < "$rigStray" )" "# rig project||## First||first body||## Stray part||new stray body||## Last||last body|"
rigOp --magic-section-upsert "$rigStray" --section 'rig project' --text x > /dev/null
rigAssert "control: the title itself is still refused" "$( cat "$rigTmp/rig.rc" ):$( grep -c 'level-1 heading' "$rigTmp/rig.err" )" "1:1"

echo "-- 4. in a git checkout, a file behind its upstream is not edited (S12.28) --"
## An upstream with one more commit on MAGIC.md than the clone has fetched... the clone fetches it, so HEAD is behind @{u}.
rigUp="$rigTmp/upstream" ; rigClone="$rigTmp/clone"
git init -q "$rigUp" && ( cd "$rigUp" && git config user.email rig@rig && git config user.name rig && printf '# up\n\n## Purpose\n\nOne.\n' > MAGIC.md && git add MAGIC.md && git commit -q -m one ) 2> /dev/null
git clone -q "$rigUp" "$rigClone" 2> /dev/null && ( cd "$rigClone" && git config user.email rig@rig && git config user.name rig ) 2> /dev/null
( cd "$rigUp" && printf '# up\n\n## Purpose\n\nTwo.\n' > MAGIC.md && git commit -q -am two ) 2> /dev/null
( cd "$rigClone" && git fetch -q ) 2> /dev/null
rigBefore4="$( cat "$rigClone/MAGIC.md" )"
rigOp --magic-section-upsert "$rigClone/MAGIC.md" --section Purpose --text 'Three.' > /dev/null
rigAssert "a file behind its upstream is refused, with pull named" "$( cat "$rigTmp/rig.rc" ):$( grep -c 'behind its upstream by 1 commit' "$rigTmp/rig.err" ):$( grep -c 'pull the checkout first' "$rigTmp/rig.err" )" "1:1:1"
rigAssert "and nothing was written"                       "$( [ "$( cat "$rigClone/MAGIC.md" )" = "$rigBefore4" ] && printf same || printf changed )" same
( cd "$rigClone" && git pull -q --ff-only ) 2> /dev/null
rigAssert "once current, the edit lands"                   "$( rigOp --magic-section-upsert "$rigClone/MAGIC.md" --section Purpose --text 'Three.' )" "MAGIC-SECTION: updated Purpose in $rigClone/MAGIC.md"
( cd "$rigUp" && printf '# up\n\n## Purpose\n\nFour.\n' > MAGIC.md && git commit -q -am four ) 2> /dev/null
( cd "$rigClone" && git fetch -q ) 2> /dev/null
rigAssert "a file with a local change is edited, behind or not: it is the member's own work" "$( rigOp --magic-section-upsert "$rigClone/MAGIC.md" --section Purpose --text 'Five.' )" "MAGIC-SECTION: updated Purpose in $rigClone/MAGIC.md"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ MAGIC SECTION UPSERT CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  warn: a write to a MAGIC.md may touch more than its one section, or refuse nothing" >&2
	echo "  fix:  AgentsToolsMagicSectionUpsert in sh-lib/knowledge/AgentsTools.InternOpMagicSection.exec.include" >&2
	exit 1
fi
echo "MAGIC_SECTION_UPSERT: OK ($rigPass assertions, offline)"
