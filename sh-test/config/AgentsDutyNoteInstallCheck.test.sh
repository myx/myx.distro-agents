#!/usr/bin/env bash
## Behavioural check on the duty note installer (`AgentsToolsDutyNoteInstall` of
## sh-lib/config/AgentsTools.DutyNoteInstall.decl.include) and on its call in the installer include
## (`sh-lib/config/AgentsTools.OpInstallWorkspaceIntegrations.exec.include`).
## Held, one case per statement:
##   1. a rig home with no .claude/CLAUDE.md gets one that holds the section only, after scope user-home
##   2. a file whose section stands second gets it first, and every other line is byte-identical
##   3. a second run changes no byte and prints UNCHANGED for each file
##   4. a rig workspace with source/rigns/util.repository-rigns gets the section first in that
##      project's CLAUDE.md and AGENTS.md, after scope workspace
##   5. a project that is no util.repository-* project gets no file
##   6. the real HOME is not touched: every call names the rig home
##   7. the installer include calls the function for the named scope and for both scopes
## Offline: it writes only its own rig, and reads the package at the origin.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigInclude="$rigPackage/sh-lib/config/AgentsTools.DutyNoteInstall.decl.include"
rigInstaller="$rigPackage/sh-lib/config/AgentsTools.OpInstallWorkspaceIntegrations.exec.include"
rigTemplate="$rigPackage/sh-lib/templates/claude-md.duty-note.section.format.md"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -d "$rigPackage" ] || rigRefuse "the package is not at the origin this run resolves: $rigPackage"
[ -f "$rigInclude" ] || rigRefuse "the duty note include is missing: $rigInclude"
[ -f "$rigInstaller" ] || rigRefuse "the installer include is missing: $rigInstaller"
[ -f "$rigTemplate" ] || rigRefuse "the duty note template is missing: $rigTemplate"
. "$rigInclude" || rigRefuse "the duty note include could not be loaded: $rigInclude"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDutyNoteInstallCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigSection="$( awk -f "$rigPackage/sh-test/config/AgentsDutyNoteSectionText.awk" "$rigTemplate" )"
[ -n "$rigSection" ] || rigRefuse "the duty note template holds no section text: $rigTemplate"
printf '%s\n' "$rigSection" > "$rigTmp/section.only"

rigPass=0 ; rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigSame(){ ## want-file, got-file -- `same`, or `differs`
	if cmp -s "$1" "$2" ; then printf same ; else printf differs ; fi
}
rigOut="" ; rigRc=0 ; rigErr="$rigTmp/stderr.txt"
rigUseHome="$rigTmp/home"
rigCall(){ ## scope, workspace -- the installer's standard output and status, its standard error kept apart
	rigOut="$( HOME="$rigUseHome" AgentsToolsDutyNoteInstall "$1" "$2" 2> "$rigErr" )" ; rigRc=$?
	case "$rigRc" in 127) rigOut="missing" ;; esac
}

rigWs="$rigTmp/ws"
rigHome="$rigTmp/home"
rigHomeAlt="$rigTmp/home-alt"
rigRigns="$rigWs/source/rigns/util.repository-rigns"
rigAlpha="$rigWs/source/rigns/rig.alpha"
mkdir -p "$rigHome" "$rigHomeAlt" "$rigRigns" "$rigAlpha" || rigRefuse "cannot make the rig"
rigRealNote="$HOME/.claude/CLAUDE.md"
rigRealBefore="$( [ -f "$rigRealNote" ] && LC_ALL=C cksum < "$rigRealNote" || printf none )"

echo "-- 1. a rig home with no .claude/CLAUDE.md gets one, holding the section only --"
rigUseHome="$rigHome"
rigCall user-home "$rigWs"
rigAssert "the file is made and named, rc 0" "$rigRc:$rigOut" "0:CHANGED $rigHome/.claude/CLAUDE.md"
rigAssert "the new file holds the section text and one newline" "$( rigSame "$rigTmp/section.only" "$rigHome/.claude/CLAUDE.md" )" same
rigAssert "the home holds .claude/CLAUDE.md and no other file, and no global AGENTS.md" "$( cd "$rigHome" && find . -type f | LC_ALL=C sort | LC_ALL=C tr '\n' ' ' )" "./.claude/CLAUDE.md "

echo "-- 2. a file whose section stands second gets it first, and every other line is byte-identical --"
mkdir -p "$rigHomeAlt/.claude" || rigRefuse "cannot make the second rig home"
cat > "$rigHomeAlt/.claude/CLAUDE.md" <<'EOF'
# Intro
alpha

# Magic-Team duty note
old text

# Two
beta
EOF
rigUseHome="$rigHomeAlt"
rigCall user-home "$rigWs"
rigAssert "the file is rewritten and named, rc 0" "$rigRc:$rigOut" "0:CHANGED $rigHomeAlt/.claude/CLAUDE.md"
{ printf '%s\n\n' "$rigSection" ; printf '%s\n' '# Intro' 'alpha' '' '# Two' 'beta' ; } > "$rigTmp/case2.expected"
rigAssert "the section stands first, then one blank line, then the file's own lines" "$( rigSame "$rigTmp/case2.expected" "$rigHomeAlt/.claude/CLAUDE.md" )" same

echo "-- 3. a second run changes no byte and prints UNCHANGED for each file --"
cp "$rigHome/.claude/CLAUDE.md" "$rigTmp/home.before"
rigUseHome="$rigHome"
rigCall user-home "$rigWs"
rigAssert "the home file prints UNCHANGED, rc 0" "$rigRc:$rigOut" "0:UNCHANGED $rigHome/.claude/CLAUDE.md"
rigAssert "the home file's bytes stay as they were" "$( rigSame "$rigTmp/home.before" "$rigHome/.claude/CLAUDE.md" )" same
rigUseHome="$rigHomeAlt"
rigCall user-home "$rigWs"
rigAssert "the second home file also prints UNCHANGED, rc 0" "$rigRc:$rigOut" "0:UNCHANGED $rigHomeAlt/.claude/CLAUDE.md"

echo "-- 4. scope workspace puts the section first in a util.repository-* project's CLAUDE.md and AGENTS.md --"
printf '%s\n' '# rigns CLAUDE.md' 'the project note' > "$rigRigns/CLAUDE.md"
rigUseHome="$rigHome"
rigCall workspace "$rigWs"
rigExpectOut="$( printf 'CHANGED %s\nCHANGED %s' "$rigRigns/CLAUDE.md" "$rigRigns/AGENTS.md" )"
rigAssert "rc 0, and one CHANGED line per project file" "$rigRc:$rigOut" "0:$rigExpectOut"
{ printf '%s\n\n' "$rigSection" ; printf '%s\n' '# rigns CLAUDE.md' 'the project note' ; } > "$rigTmp/case4.expected"
rigAssert "the project CLAUDE.md holds the section first and its own lines after" "$( rigSame "$rigTmp/case4.expected" "$rigRigns/CLAUDE.md" )" same
rigAssert "the project AGENTS.md is made and holds the section only" "$( rigSame "$rigTmp/section.only" "$rigRigns/AGENTS.md" )" same
cp "$rigRigns/CLAUDE.md" "$rigTmp/rigns-claude.before"
cp "$rigRigns/AGENTS.md" "$rigTmp/rigns-agents.before"
rigCall workspace "$rigWs"
rigExpectAgain="$( printf 'UNCHANGED %s\nUNCHANGED %s' "$rigRigns/CLAUDE.md" "$rigRigns/AGENTS.md" )"
rigAssert "a second workspace run prints UNCHANGED for both project files, rc 0" "$rigRc:$rigOut" "0:$rigExpectAgain"
rigAssert "the project CLAUDE.md bytes stay as they were" "$( rigSame "$rigTmp/rigns-claude.before" "$rigRigns/CLAUDE.md" )" same
rigAssert "the project AGENTS.md bytes stay as they were" "$( rigSame "$rigTmp/rigns-agents.before" "$rigRigns/AGENTS.md" )" same
rigAssert "no temporary is left beside a file it wrote" "$( find "$rigTmp" \( -name 'CLAUDE.md.??????' -o -name 'AGENTS.md.??????' \) -type f | grep -c . )" 0

echo "-- 5. a project that is no util.repository-* project gets no file --"
rigAssert "the rig.alpha folder holds no file" "$( ls -A "$rigAlpha" | grep -c . )" 0

echo "-- 6. the real HOME is not touched: the check names the rig home in every call --"
rigRealAfter="$( [ -f "$rigRealNote" ] && LC_ALL=C cksum < "$rigRealNote" || printf none )"
rigAssert "the real HOME's CLAUDE.md is byte-identical after every call" "$rigRealAfter" "$rigRealBefore"

echo "-- 7. the installer include calls the function for each scope --"
bash -n "$rigInstaller" ; rigParseRc=$?
rigAssert "the installer include parses under bash" "$rigParseRc" 0
rigAssert "the installer include loads the DutyNoteInstall include on the function it calls, AgentsToolsDutyNoteInstall" "$( LC_ALL=C grep -c -F 'type AgentsToolsDutyNoteInstall > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/config/AgentsTools.DutyNoteInstall.decl.include"' "$rigInstaller" )" 1
rigAssert "it calls the installer with the scope the caller named" "$( LC_ALL=C grep -c -F 'AgentsToolsDutyNoteInstall "$scope" "$workspace"' "$rigInstaller" )" 1
rigAssert "it calls the installer for user-home" "$( LC_ALL=C grep -c -F 'AgentsToolsDutyNoteInstall user-home "$workspace"' "$rigInstaller" )" 1
rigAssert "it calls the installer for workspace" "$( LC_ALL=C grep -c -F 'AgentsToolsDutyNoteInstall workspace "$workspace"' "$rigInstaller" )" 1
rigAssert "every duty note call carries a 🙋 WARNING fallback" "$( LC_ALL=C grep -F 'AgentsToolsDutyNoteInstall ' "$rigInstaller" | LC_ALL=C grep -v -F 'type AgentsToolsDutyNoteInstall ' | LC_ALL=C grep -c -v -F '🙋 WARNING: ' )" 0

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ DUTY NOTE INSTALL CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  fix:  the duty note installer in sh-lib/config/ -- never the assertion" >&2
	exit 1
fi
printf 'DUTY_NOTE_INSTALL: OK (%d assertions, offline)\n' "$rigPass"
