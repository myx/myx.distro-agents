#!/usr/bin/env bash
## Behavioural check on the read-only repository history operation (`--get-path-history`), run rather than read, against repositories built here with fixed author and committer dates (test code may run git; members may not): a path inside the workspace and an absolute path inside a readable access root are read; a path outside the roots, a symlink that leaves them and a directory that is not a repository are refused with exit 1 and skipped, while the other paths still print; the history of a deleted file; --since and --until as whole days (--until inclusive of 23:59); --limit and its truncation line, 1000 the most; a malformed date, injected shell text and a bad limit refused with nothing run or created; one `## <path>` block per path; the line shape; the repository byte-unchanged; the help pair.
## Each refusal has an accepted sibling. Offline, a rig tree only: every call goes through one `env -i` whose child refuses to start unless MMDAPP sits under this rig's mktemp tree; the operation's name is spelled once, in rigOpName.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigTool="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
for rigHelpInclude in "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/Help.DistroAgentsTools.include ; do break ; done
for rigHelpManual in "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/Help.DistroAgentsTools.help.md ; do break ; done
rigOpName="--get-path-history"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
command -v git > /dev/null 2>&1 || rigRefuse "no git on this machine, so no rig repository can be built"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsMemberGitRepoHistoryCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'chmod -R u+rwx "$rigTmp" 2> /dev/null ; rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}

## The readable roots beside the workspace are the reference read roots the access-root function names, $HOME/.claude/skills among them; the two rig roots sit there.
rigHome="$rigTmp/home" ; rigWs="$rigTmp/ws" ; rigRoot1="$rigHome/.claude/skills/root1" ; rigRoot2="$rigHome/.claude/skills/root2" ; rigOutside="$rigTmp/outside"
mkdir -p "$rigWs/.local/.agents" "$rigRoot1" "$rigRoot2" "$rigOutside" "$rigHome/.claude/skills"

rigGit(){ ## repository, author date, subject, then the git commit arguments... -- one commit with both dates fixed
	local gitRepo="$1" gitDate="$2" gitSubject="$3" ; shift 3
	( cd "$gitRepo" && GIT_AUTHOR_DATE="$gitDate" GIT_COMMITTER_DATE="$gitDate" GIT_AUTHOR_NAME="Rig Author" GIT_AUTHOR_EMAIL="rig@example.invalid" \
		GIT_COMMITTER_NAME="Rig Author" GIT_COMMITTER_EMAIL="rig@example.invalid" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
		git -c commit.gpgsign=false commit -q -m "$gitSubject" "$@" )
}
rigLongSubject="$( LC_ALL=C awk 'BEGIN { for ( charNo = 1 ; charNo <= 300 ; charNo++ ) printf "%s", substr("abcdefghij", ( charNo % 10 ) + 1, 1) ; }' )"

## The workspace repository: four commits, one file deleted, one subject far over 200.
( cd "$rigWs" && GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git init -q . )
printf '*\n!*.txt\n!.gitignore\n' > "$rigWs/.gitignore"
printf 'one\n' > "$rigWs/a.txt" ; ( cd "$rigWs" && GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git add -A -- a.txt .gitignore ) ; rigGit "$rigWs" "2026-03-01T10:00:00 +0000" "first commit"
printf 'two\n' > "$rigWs/a.txt" ; printf 'doomed\n' > "$rigWs/gone.txt" ; ( cd "$rigWs" && GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git add -A -- a.txt gone.txt ) ; rigGit "$rigWs" "2026-03-05T23:59:00 +0000" "second commit"
printf 'three\n' > "$rigWs/a.txt" ; rm -f "$rigWs/gone.txt" ; ( cd "$rigWs" && GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git add -A -- a.txt gone.txt ) ; rigGit "$rigWs" "2026-03-10T09:00:00 +0300" "third commit"
printf 'long\n' > "$rigWs/long.txt" ; ( cd "$rigWs" && GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git add -A -- long.txt ) ; rigGit "$rigWs" "2026-03-11T12:00:00 +0000" "$rigLongSubject"
## A readable root holding one repository, a readable root holding none, and a repository no root names.
( cd "$rigRoot1" && GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git init -q . ) ; printf 'r\n' > "$rigRoot1/r.txt" ; ( cd "$rigRoot1" && GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git add -A -- r.txt ) ; rigGit "$rigRoot1" "2026-03-02T08:00:00 +0000" "root commit"
printf 'plain\n' > "$rigRoot2/plain.txt"
( cd "$rigOutside" && GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git init -q . ) ; printf 'o\n' > "$rigOutside/o.txt" ; ( cd "$rigOutside" && GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git add -A -- o.txt ) ; rigGit "$rigOutside" "2026-03-03T08:00:00 +0000" "outside commit"
ln -s "$rigOutside" "$rigWs/link-out" ; ln -s "$rigRoot1" "$rigWs/link-root"

rigC1="$( cd "$rigWs" && git log --format='%H%x09%s' | LC_ALL=C awk -F'\t' '$2 == "first commit" { print $1 ; }' )"
rigAssert "control: the rig workspace repository has the 3 commits that touch a.txt" "$( cd "$rigWs" && git log --format=%s -- a.txt | LC_ALL=C tr '\n' '|' )" "third commit|second commit|first commit|"
rigAssert "control: the root repository has its one commit"               "$( cd "$rigRoot1" && git log --format=%s | LC_ALL=C tr '\n' '|' )" "root commit|"

rigRun(){ ## result prefix, arguments of the operation... -- one call from the workspace; <prefix>.out .err .rc
	local runOut="$1" ; shift
	case "$rigWs" in "$rigTmp"/*) ;; *) rigRefuse "the workspace is outside this rig's own tree: $rigWs" ;; esac
	( cd "$rigWs" && env -i HOME="$rigHome" PATH="$PATH" TZ=UTC GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" RIG_TMP="$rigTmp" \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; exec bash "$0" "$@"' "$rigTool" "$rigOpName" "$@" ) > "$runOut.out" 2> "$runOut.err" < /dev/null
	printf '%s' "$?" > "$runOut.rc"
}
rigTreeSum(){ ## repository -- one checksum over every file of its .git tree, names included
	( cd "$1/.git" && find . -type f | LC_ALL=C sort | while IFS= read -r treeFile ; do printf '%s %s\n' "$treeFile" "$( cksum < "$treeFile" )" ; done ) | cksum
}

echo "-- a path inside the workspace --"
rigRun "$rigTmp/r1" a.txt
rigAssert "relative path: exit 0, one block headed by the path made absolute, 3 commit lines" "$( cat "$rigTmp/r1.rc" ) $( LC_ALL=C grep -c '^## ' "$rigTmp/r1.out" || : ) $( LC_ALL=C grep -c -x "## $rigWs/a.txt" "$rigTmp/r1.out" || : ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r1.out" )" "0 1 1 3"
rigAssert "newest first"                                         "$( LC_ALL=C awk -F'\t' 'NF == 4 { printf "%s|", $4 ; }' "$rigTmp/r1.out" )" "third commit|second commit|first commit|"
rigRun "$rigTmp/r1b" "$rigWs/a.txt"
rigAssert "the same file by its absolute path: exit 0, one block headed by that path, 3 commit lines" "$( cat "$rigTmp/r1b.rc" ) $( LC_ALL=C grep -c '^## ' "$rigTmp/r1b.out" || : ) $( LC_ALL=C grep -c -x "## $rigWs/a.txt" "$rigTmp/r1b.out" || : ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r1b.out" )" "0 1 1 3"
rigRun "$rigTmp/r1c" a.txt
rigAssert "nothing is printed on stderr for an accepted path"    "$( LC_ALL=C grep -v -e '^SystemContext' -e '^AgentsContext' -e '⛔ ERROR: SystemContext' "$rigTmp/r1c.err" 2> /dev/null | LC_ALL=C awk 'END { print NR ; }' )" 0

echo "-- an absolute path inside a readable access root --"
rigRun "$rigTmp/r2" "$rigRoot1/r.txt"
rigAssert "inside the configured root: exit 0, one block, its one commit" "$( cat "$rigTmp/r2.rc" ) $( LC_ALL=C grep -c '^## ' "$rigTmp/r2.out" || : ) $( LC_ALL=C awk -F'\t' 'NF == 4 { printf "%s|", $4 ; }' "$rigTmp/r2.out" )" "0 1 root commit|"

echo "-- a path outside the roots --"
rigRun "$rigTmp/r3" "$rigOutside/o.txt"
rigAssert "outside every root: exit 1"                           "$( cat "$rigTmp/r3.rc" )" 1
rigAssert "it is refused with an error naming the readable roots" "$( LC_ALL=C grep -c "⛔ ERROR: DistroAgentsKnowledge $rigOpName" "$rigTmp/r3.err" || : ) $( LC_ALL=C grep -c -F -- 'outside the readable roots' "$rigTmp/r3.err" || : )" "1 1"
rigAssert "it is skipped: no block and no commit line on stdout" "$( LC_ALL=C grep -c '^## ' "$rigTmp/r3.out" || : ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r3.out" )" "0 0"
rigAssert "sibling: the retired CLIENT_ACCESS_ROOTS_EXTRA naming its root opens nothing" \
	"$( printf 'CLIENT_ACCESS_ROOTS_EXTRA=%s\n' "$rigOutside" > "$rigWs/.local/.agents/magic-team.agent.env" ; rigRun "$rigTmp/r3b" "$rigOutside/o.txt" ; printf '%s %s' "$( cat "$rigTmp/r3b.rc" )" "$( LC_ALL=C grep -c '^## ' "$rigTmp/r3b.out" || : )" )" "1 0"
rm -f "$rigWs/.local/.agents/magic-team.agent.env"

echo "-- the history of a deleted file --"
rigRun "$rigTmp/r4" gone.txt
rigAssert "a file that no longer exists: exit 0 and its add and its delete"  "$( cat "$rigTmp/r4.rc" ) $( LC_ALL=C awk -F'\t' 'NF == 4 { printf "%s|", $4 ; }' "$rigTmp/r4.out" )" "0 third commit|second commit|"
rigRun "$rigTmp/r4b" never-existed.txt
rigAssert "control: a name that never existed in the repository prints a block with no commit line, exit 0" "$( cat "$rigTmp/r4b.rc" ) $( LC_ALL=C grep -c '^## ' "$rigTmp/r4b.out" || : ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r4b.out" )" "0 1 0"

echo "-- --since and --until, whole days, until inclusive --"
rigRun "$rigTmp/r5a" --until 2026-03-05 a.txt
rigAssert "--until 2026-03-05 includes the commit at 23:59 that day"       "$( LC_ALL=C awk -F'\t' 'NF == 4 { printf "%s|", $4 ; }' "$rigTmp/r5a.out" )" "second commit|first commit|"
rigRun "$rigTmp/r5b" --until 2026-03-04 a.txt
rigAssert "control: --until the day before leaves that commit out"          "$( LC_ALL=C awk -F'\t' 'NF == 4 { printf "%s|", $4 ; }' "$rigTmp/r5b.out" )" "first commit|"
rigRun "$rigTmp/r5c" --since 2026-03-05 a.txt
rigAssert "--since 2026-03-05 includes that day and after"                  "$( LC_ALL=C awk -F'\t' 'NF == 4 { printf "%s|", $4 ; }' "$rigTmp/r5c.out" )" "third commit|second commit|"
rigRun "$rigTmp/r5d" --since 2026-03-06 a.txt
rigAssert "control: --since the day after leaves it out"                    "$( LC_ALL=C awk -F'\t' 'NF == 4 { printf "%s|", $4 ; }' "$rigTmp/r5d.out" )" "third commit|"
rigRun "$rigTmp/r5e" --since 2026-03-05 --until 2026-03-05 a.txt
rigAssert "both on the same day: that day's commit alone"                   "$( LC_ALL=C awk -F'\t' 'NF == 4 { printf "%s|", $4 ; }' "$rigTmp/r5e.out" )" "second commit|"
rigAssert "all exit 0"                                                      "$( cat "$rigTmp/r5a.rc" )$( cat "$rigTmp/r5b.rc" )$( cat "$rigTmp/r5c.rc" )$( cat "$rigTmp/r5d.rc" )$( cat "$rigTmp/r5e.rc" )" 00000

echo "-- --limit and the truncation line --"
rigRun "$rigTmp/r6a" --limit 2 a.txt
rigAssert "--limit 2 over 3 commits prints 2, the newest, and one truncation line on stdout" "$( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r6a.out" ) $( LC_ALL=C awk -F'\t' '$0 !~ /^## / && NF != 4 && $0 != "" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r6a.out" ) $( LC_ALL=C awk -F'\t' 'NF == 4 { printf "%s|", $4 ; }' "$rigTmp/r6a.out" )" "2 1 third commit|second commit|"
rigRun "$rigTmp/r6b" --limit 3 a.txt
rigAssert "control: --limit 3 over 3 commits prints 3 and no truncation line" "$( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r6b.out" ) $( LC_ALL=C awk -F'\t' '$0 !~ /^## / && NF != 4 && $0 != "" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r6b.out" )" "3 0"
rigRun "$rigTmp/r6c" a.txt
rigAssert "control: no --limit prints all 3 and no truncation line"          "$( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r6c.out" ) $( LC_ALL=C awk -F'\t' '$0 !~ /^## / && NF != 4 && $0 != "" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r6c.out" )" "3 0"
rigRun "$rigTmp/r6d" --limit 1001 a.txt
rigAssert "--limit above 1000 is refused, with an error, nothing printed"    "$( [ "$( cat "$rigTmp/r6d.rc" )" -ne 0 ] && printf refused || printf accepted ) $( LC_ALL=C grep -c "⛔ ERROR: DistroAgentsKnowledge $rigOpName" "$rigTmp/r6d.err" || : ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r6d.out" )" "refused 1 0"
rigRun "$rigTmp/r6e" --limit 1000 a.txt
rigAssert "sibling: --limit 1000 is accepted"                               "$( cat "$rigTmp/r6e.rc" ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r6e.out" )" "0 3"
rigRun "$rigTmp/r6f" --limit abc a.txt
rigAssert "a --limit that is not a number is refused"                       "$( [ "$( cat "$rigTmp/r6f.rc" )" -ne 0 ] && printf refused || printf accepted ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r6f.out" )" "refused 0"
rigRun "$rigTmp/r6g" --limit 0 a.txt
rigAssert "a --limit of 0 is refused"                                       "$( [ "$( cat "$rigTmp/r6g.rc" )" -ne 0 ] && printf refused || printf accepted ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r6g.out" )" "refused 0"

echo "-- a malformed date or injected text is refused and nothing is run --"
rigRun "$rigTmp/r7a" --since "x; touch $rigTmp/rig-injected" a.txt
rigAssert "--since with shell text: refused, an error, nothing printed"      "$( [ "$( cat "$rigTmp/r7a.rc" )" -ne 0 ] && printf refused || printf accepted ) $( LC_ALL=C grep -c "⛔ ERROR: DistroAgentsKnowledge $rigOpName" "$rigTmp/r7a.err" || : ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r7a.out" )" "refused 1 0"
rigAssert "and nothing was created"                                         "$( [ -e "$rigTmp/rig-injected" ] || [ -e "$rigWs/rig-injected" ] && printf created || printf none )" none
rigRun "$rigTmp/r7b" --until '$(touch '"$rigTmp"'/rig-injected2)' a.txt
rigAssert "--until with a command substitution: refused and nothing created" "$( [ "$( cat "$rigTmp/r7b.rc" )" -ne 0 ] && printf refused || printf accepted ) $( [ -e "$rigTmp/rig-injected2" ] && printf created || printf none )" "refused none"
rigRun "$rigTmp/r7c" --since 2026-13-45 a.txt
rigAssert "an impossible date is refused"                                   "$( [ "$( cat "$rigTmp/r7c.rc" )" -ne 0 ] && printf refused || printf accepted ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r7c.out" )" "refused 0"
rigRun "$rigTmp/r7f" --until 2026-02-29 a.txt
rigAssert "February 29 in a year that is not a leap year is refused"        "$( [ "$( cat "$rigTmp/r7f.rc" )" -ne 0 ] && printf refused || printf accepted ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r7f.out" )" "refused 0"
rigRun "$rigTmp/r7g" --until 2024-02-29 a.txt
rigAssert "sibling: February 29 in a leap year is accepted"                 "$( cat "$rigTmp/r7g.rc" )" 0
rigRun "$rigTmp/r7h" --since 2026-04-31 a.txt
rigAssert "April 31 is refused"                                             "$( [ "$( cat "$rigTmp/r7h.rc" )" -ne 0 ] && printf refused || printf accepted )" refused
rigRun "$rigTmp/r7i" --since 2026-09-08 --until 2026-12-31 a.txt
rigAssert "sibling: 08 and 09 are read as decimal, 12-31 is accepted"       "$( cat "$rigTmp/r7i.rc" )" 0
rigRun "$rigTmp/r7d" --since 20260301 a.txt
rigAssert "a date not written YYYY-MM-DD is refused"                        "$( [ "$( cat "$rigTmp/r7d.rc" )" -ne 0 ] && printf refused || printf accepted )" refused
rigRun "$rigTmp/r7e" --since 2026-03-01 a.txt
rigAssert "sibling: a valid date is accepted"                               "$( cat "$rigTmp/r7e.rc" ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r7e.out" )" "0 3"

echo "-- a directory that is not a repository --"
rigRun "$rigTmp/r8" "$rigRoot2/plain.txt"
rigAssert "inside a root but in no repository: exit 1, an error, skipped"    "$( cat "$rigTmp/r8.rc" ) $( LC_ALL=C grep -c "⛔ ERROR: DistroAgentsKnowledge $rigOpName" "$rigTmp/r8.err" || : ) $( LC_ALL=C grep -c '^## ' "$rigTmp/r8.out" || : ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r8.out" )" "1 1 0 0"
rigAssert "sibling: a path inside a repository in a root is accepted"        "$( cat "$rigTmp/r2.rc" )" 0

echo "-- a symlink in the workspace --"
rigRun "$rigTmp/r9a" link-out
rigAssert "a symlink pointing outside the roots: exit 1, an error, skipped" "$( cat "$rigTmp/r9a.rc" ) $( LC_ALL=C grep -c "⛔ ERROR: DistroAgentsKnowledge $rigOpName" "$rigTmp/r9a.err" || : ) $( LC_ALL=C grep -c '^## ' "$rigTmp/r9a.out" || : ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r9a.out" )" "1 1 0 0"
rigRun "$rigTmp/r9c" link-out/o.txt
rigAssert "and so is a path through it, never read from the repository it leads to" "$( LC_ALL=C grep -c '^## ' "$rigTmp/r9c.out" || : ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r9c.out" ) $( LC_ALL=C awk -F'\t' 'NF == 4 { printf "%s|", $4 ; }' "$rigTmp/r9c.out" )" "0 0 "
rigAssert "sibling: that repository named by its real path is outside the roots too, refused with the hint, so the refusal is the symlink's own" "$( cat "$rigTmp/r3.rc" ) $( LC_ALL=C grep -c -F -- 'outside the readable roots' "$rigTmp/r3.err" || : )" "1 1"
rigRun "$rigTmp/r9b" "$rigRoot1/r.txt"
rigAssert "sibling: a real path inside a configured root is accepted"        "$( cat "$rigTmp/r9b.rc" ) $( LC_ALL=C grep -c '^## ' "$rigTmp/r9b.out" || : ) $( LC_ALL=C awk -F'\t' 'NF == 4 { printf "%s|", $4 ; }' "$rigTmp/r9b.out" )" "0 1 root commit|"
rigRun "$rigTmp/r9d" link-root
rigAssert "pinned current behaviour: a symlink is refused whatever it points at, so one into a configured root is refused too" "$( cat "$rigTmp/r9d.rc" ) $( LC_ALL=C grep -c '^## ' "$rigTmp/r9d.out" || : ) $( LC_ALL=C grep -c -F -- 'symbolic link' "$rigTmp/r9d.err" || : )" "1 0 1"

echo "-- two paths, two repositories --"
rigRun "$rigTmp/r10a" a.txt "$rigRoot1/r.txt"
rigAssert "two repositories give two blocks, each headed by its path, exit 0" "$( cat "$rigTmp/r10a.rc" ) $( LC_ALL=C grep -c '^## ' "$rigTmp/r10a.out" || : ) $( LC_ALL=C grep -c -x -e "## $rigWs/a.txt" -e "## $rigRoot1/r.txt" "$rigTmp/r10a.out" || : ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r10a.out" )" "0 2 2 4"
rigRun "$rigTmp/r10b" a.txt "$rigOutside/o.txt"
rigAssert "one skipped path gives exit 1 while the other still prints"       "$( cat "$rigTmp/r10b.rc" ) $( LC_ALL=C grep -c '^## ' "$rigTmp/r10b.out" || : ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r10b.out" ) $( LC_ALL=C grep -c -F -- 'outside the readable roots' "$rigTmp/r10b.err" || : )" "1 1 3 1"
rigRun "$rigTmp/r10c" "$rigOutside/o.txt" a.txt
rigAssert "and the order of the paths does not matter"                       "$( cat "$rigTmp/r10c.rc" ) $( LC_ALL=C grep -c '^## ' "$rigTmp/r10c.out" || : ) $( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r10c.out" )" "1 1 3"

echo "-- the shape of a commit line --"
rigRun "$rigTmp/r11" a.txt
rigAssert "four tab separated fields: date, author, hash, subject"         "$( LC_ALL=C awk -F'\t' 'NF == 4 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r11.out" )" 3
rigAssert "the date is YYYY-MM-DD HH:MM +ZZZZ on every line"               "$( LC_ALL=C awk -F'\t' 'NF == 4 && $1 ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] [0-9][0-9]:[0-9][0-9] [+-][0-9][0-9][0-9][0-9]$/ { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r11.out" )" 3
rigAssert "the oldest commit's date, exactly"                              "$( LC_ALL=C awk -F'\t' 'NF == 4 && $4 == "first commit" { print $1 ; }' "$rigTmp/r11.out" )" "2026-03-01 10:00 +0000"
rigAssert "the author is the commit's author"                              "$( LC_ALL=C awk -F'\t' 'NF == 4 && $2 != "Rig Author" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r11.out" )" 0
rigAssert "the hash field is the start of the real commit hash"            "$( LC_ALL=C awk -F'\t' -v fullHash="$rigC1" 'NF == 4 && $4 == "first commit" && length($3) >= 7 && substr(fullHash, 1, length($3)) == $3 { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r11.out" )" 1
rigRun "$rigTmp/r11b" long.txt
rigAssert "a subject over 200 characters is cut: a prefix of it, at most 200" "$( LC_ALL=C awk -F'\t' -v fullSubject="$rigLongSubject" 'NF == 4 { print ( length($4) <= 200 && length($4) >= 197 && substr(fullSubject, 1, length($4)) == $4 ) ? "cut" : "wrong:" length($4) ; }' "$rigTmp/r11b.out" )" cut
rigAssert "control: a short subject is not touched"                        "$( LC_ALL=C awk -F'\t' 'NF == 4 && $4 == "first commit" { hitCount++ ; } END { print hitCount + 0 ; }' "$rigTmp/r11.out" )" 1

echo "-- the repository is byte-unchanged --"
rigBefore="$( rigTreeSum "$rigWs" ) $( rigTreeSum "$rigRoot1" )"
rigRun "$rigTmp/r12a" a.txt gone.txt long.txt "$rigRoot1/r.txt"
rigRun "$rigTmp/r12b" --limit 1 --since 2026-03-01 --until 2026-03-31 a.txt
rigRun "$rigTmp/r12c" "$rigOutside/o.txt" a.txt
rigAssert "control: those calls did run and print"                         "$( LC_ALL=C grep -c '^## ' "$rigTmp/r12a.out" || : ) $( LC_ALL=C grep -c '^## ' "$rigTmp/r12c.out" || : )" "4 1"
rigAssert "the .git trees of the workspace and the root are identical before and after" "$( rigTreeSum "$rigWs" ) $( rigTreeSum "$rigRoot1" )" "$rigBefore"
rigAssert "no index.lock was left in either"                               "$( [ ! -e "$rigWs/.git/index.lock" ] && printf none || printf present ) $( [ ! -e "$rigRoot1/.git/index.lock" ] && printf none || printf present )" "none none"
printf 'x\n' >> "$rigWs/.git/description"
rigAssert "control: the tree checksum does notice a one byte change"        "$( [ "$( rigTreeSum "$rigWs" ) $( rigTreeSum "$rigRoot1" )" = "$rigBefore" ] && printf blind || printf notices )" notices

echo "-- the help pair --"
rigAssert "the syntax echo is in the help include, once"                   "$( LC_ALL=C grep -c "^echo \"📘 syntax: DistroAgentsKnowledge.fn.sh $rigOpName" "$rigHelpInclude" || : )" 1
rigAssert "the syntax line is in the manual's list, once"                  "$( LC_ALL=C grep -c "^📘 syntax: DistroAgentsKnowledge.fn.sh $rigOpName" "$rigHelpManual" || : )" 1
rigAssert "the manual has the entry itself, once"                          "$( LC_ALL=C grep -c -E "^[[:space:]]+$rigOpName( |\$)" "$rigHelpManual" || : )" 1
rigAssert "control: the same three readers on --get-vault-item give 1 1 1" "$( LC_ALL=C grep -c "^echo \"📘 syntax: DistroAgentsItems.fn.sh --get-vault-item" "$rigHelpInclude" || : ) $( LC_ALL=C grep -c "^📘 syntax: DistroAgentsItems.fn.sh --get-vault-item" "$rigHelpManual" || : ) $( LC_ALL=C grep -c -E "^[[:space:]]+--get-vault-item( |\$)" "$rigHelpManual" || : )" "1 1 1"
rigRun "$rigTmp/r13"
rigAssert "called with no path it refuses, exit non-zero, and says the syntax" "$( [ "$( cat "$rigTmp/r13.rc" )" -ne 0 ] && printf refused || printf accepted ) $( LC_ALL=C grep -c -F -- "$rigOpName" "$rigTmp/r13.err" || : )" "refused 1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MEMBER GIT REPO HISTORY CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MEMBER_GIT_REPO_HISTORY: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
