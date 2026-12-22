#!/usr/bin/env bash
## Behavioural check on the duty note writer (`sh-lib/config/AgentsTools.DutyNote.decl.include`):
## the gate `AgentsToolsDutyNote <file>` makes a file hold exactly one `# Magic-Team duty note`
## section, first in the file, holding the text of `sh-lib/templates/claude-md.duty-note.section.format.md`.
## Held, one case per statement:
##   1. an absent file is created, and holds the section only
##   2. a first section with old text gets the template text, and its other lines stay
##   3. a section that stands second goes first
##   4. two sections become one
##   5. a file with no section gets one first, and its lines follow in order
##   6. a file with frontmatter keeps the frontmatter first, and the section follows it
##   7. a `# ` line inside a fenced code block does not end the section
##   8. a second run prints UNCHANGED and leaves the bytes as they were
##   9. every line outside a section is byte-identical before and after
##   10. no marker line appears in any result
##   11. a template that cannot be read gives rc 1, one error line, and no file written
## Offline: it writes only its own rig, and reads the package at the origin.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigInclude="$rigPackage/sh-lib/config/AgentsTools.DutyNote.decl.include"
rigTemplate="$rigPackage/sh-lib/templates/claude-md.duty-note.section.format.md"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -d "$rigPackage" ] || rigRefuse "the package is not at the origin this run resolves: $rigPackage"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsDutyNoteEnsureCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+w -- "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT
rigFiles="$rigTmp/files"
mkdir -p "$rigFiles" || rigRefuse "cannot make the rig folder"
rigSection=""
if [ -f "$rigTemplate" ] ; then
rigSection="$( LC_ALL=C awk '
	/^## section$/ { got = 1 ; next }
	got && /^```/ { if ( inFence ) exit ; inFence = 1 ; next }
	got && inFence { print }
' "$rigTemplate" )"
fi
[ ! -f "$rigInclude" ] || . "$rigInclude" || rigRefuse "the duty note include could not be loaded: $rigInclude"

rigPass=0 ; rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
rigOut="" ; rigRc=0 ; rigErr="$rigTmp/stderr.txt"
rigCall(){ ## file -- the gate's standard output and status, its standard error kept apart
	rigOut="$( AgentsToolsDutyNote "$1" 2> "$rigErr" )" ; rigRc=$?
	case "$rigRc" in 127) rigOut="missing" ;; esac
}
rigSame(){ ## want-file, got-file -- `same`, or `differs`
	if cmp -s "$1" "$2" ; then printf same ; else printf differs ; fi
}
## The whole file the writer should produce: the section, a blank line, then the body given.
printf '%s\n' "$rigSection" > "$rigTmp/section.only"
rigSectionLines="$( LC_ALL=C wc -l < "$rigTmp/section.only" | LC_ALL=C tr -d ' ' )"

echo "-- 1. an absent file is created, and holds the section only --"
rigCall "$rigFiles/case1/CLAUDE.md"
rigAssert "an absent file's folder is made and the file written, rc 0" "$rigRc:$rigOut" "0:CHANGED"
rigAssert "the new file is the section text and one newline" "$( rigSame "$rigTmp/section.only" "$rigFiles/case1/CLAUDE.md" )" same

echo "-- 2. a first section with old text gets the template text, and its other lines stay --"
cat > "$rigFiles/case2.md" <<'EOF'
# Magic-Team duty note
old text

# Notes
keep me

last line
EOF
rigCall "$rigFiles/case2.md"
rigAssert "a stale first section is rewritten, rc 0" "$rigRc:$rigOut" "0:CHANGED"
{ printf '%s\n\n' "$rigSection" ; printf '%s\n' '# Notes' 'keep me' '' 'last line' ; } > "$rigTmp/case2.expected"
rigAssert "the section holds the template text, then one blank line, then the other lines" "$( rigSame "$rigTmp/case2.expected" "$rigFiles/case2.md" )" same

echo "-- 3. a section that stands second goes first --"
cat > "$rigFiles/case3.md" <<'EOF'
# Intro
alpha

# Magic-Team duty note
old text

# Two
beta
EOF
rigCall "$rigFiles/case3.md"
rigAssert "a second section moves to the top, rc 0" "$rigRc:$rigOut" "0:CHANGED"
{ printf '%s\n\n' "$rigSection" ; printf '%s\n' '# Intro' 'alpha' '' '# Two' 'beta' ; } > "$rigTmp/case3.expected"
rigAssert "the section is first and the lines it stood between follow in order" "$( rigSame "$rigTmp/case3.expected" "$rigFiles/case3.md" )" same

echo "-- 4. two sections become one --"
cat > "$rigFiles/case4.md" <<'EOF'
# Magic-Team duty note
first old

text one

# Magic-Team duty note
second old

text two

# Tail
done
EOF
rigCall "$rigFiles/case4.md"
rigAssert "two sections are rewritten into one, rc 0" "$rigRc:$rigOut" "0:CHANGED"
{ printf '%s\n\n' "$rigSection" ; printf '%s\n' '# Tail' 'done' ; } > "$rigTmp/case4.expected"
rigAssert "one section stands first and the other lines follow once" "$( rigSame "$rigTmp/case4.expected" "$rigFiles/case4.md" )" same

echo "-- 5. a file with no section gets one first, and its lines follow in order --"
cat > "$rigFiles/case5.md" <<'EOF'
# CLAUDE.md
line one

  indented  
line two
EOF
cp "$rigFiles/case5.md" "$rigTmp/case5.before"
rigCall "$rigFiles/case5.md"
rigAssert "a file with no section gets one, rc 0" "$rigRc:$rigOut" "0:CHANGED"
{ printf '%s\n\n' "$rigSection" ; cat "$rigTmp/case5.before" ; } > "$rigTmp/case5.expected"
rigAssert "the section is first and the file's own lines follow in order" "$( rigSame "$rigTmp/case5.expected" "$rigFiles/case5.md" )" same

echo "-- 6. a file with frontmatter keeps the frontmatter first, and the section follows it --"
cat > "$rigFiles/case6.md" <<'EOF'
---
title: rig
tags: a, b
---
# Title
body line
EOF
rigCall "$rigFiles/case6.md"
rigAssert "a file with frontmatter is rewritten, rc 0" "$rigRc:$rigOut" "0:CHANGED"
{ printf '%s\n' '---' 'title: rig' 'tags: a, b' '---' '' ; printf '%s\n\n' "$rigSection" ; printf '%s\n' '# Title' 'body line' ; } > "$rigTmp/case6.expected"
rigAssert "the frontmatter stays first, one blank line, then the section, then the rest" "$( rigSame "$rigTmp/case6.expected" "$rigFiles/case6.md" )" same

echo "-- 7. a # line inside a fenced code block does not end the section --"
cat > "$rigFiles/case7.md" <<'EOF'
# Magic-Team duty note
old

```
# not a heading
```

tail inside

# Other
keep
EOF
rigCall "$rigFiles/case7.md"
rigAssert "a section holding a fenced block is rewritten, rc 0" "$rigRc:$rigOut" "0:CHANGED"
{ printf '%s\n\n' "$rigSection" ; printf '%s\n' '# Other' 'keep' ; } > "$rigTmp/case7.expected"
rigAssert "the section runs past the fenced # line to the next heading outside it" "$( rigSame "$rigTmp/case7.expected" "$rigFiles/case7.md" )" same

echo "-- 8. a second run prints UNCHANGED and leaves the bytes as they were --"
cp "$rigFiles/case2.md" "$rigTmp/case2.before"
rigCall "$rigFiles/case2.md"
rigAssert "a second run on the same file prints UNCHANGED, rc 0" "$rigRc:$rigOut" "0:UNCHANGED"
rigAssert "the bytes stay as they were" "$( rigSame "$rigTmp/case2.before" "$rigFiles/case2.md" )" same
rigAssert "and no temporary is left beside it" "$( find "$rigFiles" -name 'case2.md.??????' -type f | grep -c . )" 0

echo "-- 9. every line outside a section is byte-identical before and after --"
LC_ALL=C tail -n "+$(( rigSectionLines + 2 ))" "$rigFiles/case5.md" > "$rigTmp/case5.after"
rigAssert "the lines after the section are the file's own bytes" "$( rigSame "$rigTmp/case5.before" "$rigTmp/case5.after" )" same

echo "-- 10. no marker line appears in any result --"
rigScan="$( LC_ALL=C awk '
	FNR == 1 { if ( file != "" && heading != 1 ) bad++ ; file = FILENAME ; heading = 0 }
	$0 == "# Magic-Team duty note" { heading++ }
	/\001/ { marker++ }
	END { if ( file != "" && heading != 1 ) bad++ ; printf "%d %d\n", bad + 0, marker + 0 }
' "$rigFiles/case1/CLAUDE.md" "$rigFiles"/case?.md )"
rigAssert "every result holds one heading line and no marker byte" "$rigScan" "0 0"

echo "-- 11. a template that cannot be read gives rc 1, one error line, and no file written --"
rigOrigin="$rigTmp/origin"
rigOriginPkg="$rigOrigin/myx/myx.distro-agents"
mkdir -p "$rigOriginPkg/sh-lib/comms" "$rigOriginPkg/sh-lib/config" "$rigOriginPkg/sh-lib/templates" || rigRefuse "cannot make the rig origin"
cp "$rigPackage/sh-lib/comms/AgentsTools.ToolingTemplate.decl.include" "$rigOriginPkg/sh-lib/comms/" 2> /dev/null || :
cp "$rigPackage/sh-lib/comms/AgentsToolingTemplateFill.awk" "$rigOriginPkg/sh-lib/comms/" 2> /dev/null || :
cp "$rigPackage/sh-lib/config/AgentsDutyNoteSectionFill.awk" "$rigOriginPkg/sh-lib/config/" 2> /dev/null || :
cp "$rigPackage/sh-lib/config/AgentsDutyNoteEnsure.awk" "$rigOriginPkg/sh-lib/config/" 2> /dev/null || :
rigOut="$( MDLT_ORIGIN="$rigOrigin" AgentsToolsDutyNote "$rigFiles/case11.md" 2> "$rigErr" )" ; rigRc=$?
rigAssert "the call fails, rc 1" "$rigRc" 1
rigAssert "it prints nothing on standard output" "$rigOut" ""
rigAssert "it prints one error line" "$( LC_ALL=C grep -c . "$rigErr" || : )" 1
rigAssert "the error line carries the ⛔ ERROR mark" "$( LC_ALL=C awk 'NR == 1 { print ( index( $0, "⛔ ERROR: " ) == 1 ? "yes" : "no" ) }' "$rigErr" )" yes
rigAssert "and no file is written" "[$( [ -e "$rigFiles/case11.md" ] && printf made || printf none )]" "[none]"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ DUTY NOTE CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	echo "  fix:  the duty note writer in sh-lib/config/ -- never the assertion" >&2
	exit 1
fi
printf 'DUTY_NOTE_ENSURE: OK (%d assertions, offline)\n' "$rigPass"
