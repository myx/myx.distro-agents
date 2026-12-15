#!/usr/bin/env bash
## Behavioural check on `DistroAgentsSession.fn.sh --session-git-clone <source-tree> [<clone-name>]` of ThisSession: the one way a
## member gets a git clone of a source tree it may write to, made in the output folder of its own sandbox. Held:
##   1. the syntax: in the help, and one or two words after the operation, nothing else
##   2. the clone lands in the sandbox output folder, its path is the one line printed, it holds the committed work only, and it commits as the member
##   3. a push from the clone is refused, and the source tree's refs stay as they were (control: a plain clone of a control tree does push)
##   4. no object file of the clone is hard-linked to the source (control: a plain local clone is)
##   5. a tree outside the source roots, a clone inside the sandbox and a missing path are refused, nothing made
##   6. a name that is not one bare path segment is refused, nothing made
##   7. the same name from the same source returns the clone as it is; a name taken by another source's clone is refused
##   8. a clone that fails leaves no folder, and no manifest line
##   9. from no member, from no sandbox, and into a sandbox inside a source tree: refused, nothing made
##  10. the clone is listed once in output/copies.manifest, so the sandbox close removes it
##  11. a minted root session, whose shell carries a session and its sandbox and no member, gets its clone as the member its record names, also with --team-member naming that member; no record and no member is refused, and a member only named is the console naming one
##  12. the source trees' working files and git files are byte-identical before and after the whole check
## Guards: sh-lib/session/AgentsTools.OpSessionGitClone.exec.include, the arm of DistroAgentsSession.fn.sh that sources it.
## Red: before the operation exists every row fails, the arm answering `invalid option`. Offline: every path under one temp tree.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigSession="${rigHere%/sh-lib}/sh-scripts/DistroAgentsSession.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigSession" ] || rigRefuse "ThisSession is not at the origin this workspace resolves: $rigSession"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsSessionGitCloneCheck )" || exit 1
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
rigIn(){ ## text, needle -- yes where the text holds the needle
	case "$1" in
		*"$2"*) printf 'yes' ;;
		*) printf 'no' ;;
	esac
}

rigWs="$rigTmp/ws" ; rigSandbox="$rigTmp/sandbox" ; rigSkills="$rigTmp/skills" ; rigHome="$rigTmp/home" ; rigId="rig-clone-1"
rigPath="/usr/bin:/bin:/usr/sbin:/sbin"
rigSrc="$rigWs/source/rig.pkg" ; rigOther="$rigWs/source/other.pkg" ; rigPlain="$rigWs/.local/temp/plain" ; rigCtl="$rigTmp/ctl-src"
mkdir -p "$rigSkills/magic-team" "$rigSkills/rig-a" "$rigWs/.local/.agents" "$rigWs/source/notarepo" "$rigSandbox/output" "$rigHome" || rigRefuse "could not make the rig folders"
printf 'rig\n' > "$rigSkills/rig-a/rig-a.basic.md" ; printf 'rig\n' > "$rigSkills/rig-a/rig-a.armed.md"
printf 'rig\n' > "$rigSkills/magic-team/magic-team.basic.md" ; printf 'rig\n' > "$rigSkills/magic-team/magic-team.armed.md"

rigGit(){ ## git as the rig runs it: no guard, no caller's configuration
	env -i HOME="$rigHome" PATH="$rigPath" GIT_CONFIG_NOSYSTEM=1 /usr/bin/git "$@"
}
for rigRepo in "$rigSrc" "$rigOther" "$rigPlain" "$rigCtl" ; do
	mkdir -p "$rigRepo" && rigGit -C "$rigRepo" init -q && printf 'seed\n' > "$rigRepo/a.txt" && rigGit -C "$rigRepo" add -A \
		&& rigGit -C "$rigRepo" -c user.name=rig -c user.email=rig@rig.invalid commit -q -m seed || rigRefuse "could not make the rig repository $rigRepo"
done
printf 'not committed\n' > "$rigSrc/dirty.txt"

rigOp(){ ## operation word, then its arguments -- the call as a member's shell makes it
	( cd "$rigTmp" && env -i HOME="$rigHome" PATH="$rigPath" GIT_CONFIG_NOSYSTEM=1 MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigSkills" MDAT_GIT_SOURCE_ROOTS="$rigWs/source" MDAT_SPAWN_AGENT="${rigMember-rig-a}" MDAT_SPAWN_SESSION_ID="${rigSpawnId-$rigId}" \
		MDAT_SPAWN_SANDBOX_ROOT="${rigSandboxRoot-$rigSandbox}" bash "$rigSession" "$@" ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
	rigRc=$?
	rigOut="$( < "$rigTmp/out" )" ; rigErr="$( < "$rigTmp/err" )"
}
rigOutputs(){ ## what the sandbox output folder holds, on one line
	ls -1 "$rigSandbox/output" 2> /dev/null | LC_ALL=C sort | tr '\n' ' '
}
rigSnap(){ ## every file of the trees, with its checksum, git files included
	local snapTree
	for snapTree in "$@" ; do find "$snapTree" -type f -exec cksum {} + ; done | LC_ALL=C sort
}
rigLinks(){ ## folder -- how many object files of its .git are hard-linked to another name
	find "$1/.git/objects" -type f -links +1 2> /dev/null | wc -l | tr -d ' '
}
rigIsThere(){ ## path -- present or absent
	if [ -e "$1" ] ; then printf present ; else printf absent ; fi
}

rigSnapBefore="$( rigSnap "$rigSrc" "$rigOther" )"
rigRefsBefore="$( rigGit -C "$rigSrc" for-each-ref ; rigGit -C "$rigOther" for-each-ref )"
rigSrcHead="$( rigGit -C "$rigSrc" rev-parse HEAD )"
rigClone="$rigSandbox/output/rig.pkg"
rigManifest="$rigSandbox/output/copies.manifest"

echo "-- 1. the syntax --"
rigOp --help-syntax --session-git-clone
rigAssert "the syntax line is in the help" "$( rigIn "$rigOut$rigErr" 'DistroAgentsSession.fn.sh --session-git-clone [--team-member <team-member>] <source-tree> [<clone-name>]' )" yes
rigOp --session-git-clone
rigAssert "no word: the syntax error, nothing made" "$rigRc:$( rigIn "$rigErr" 'syntax is <source-tree> [<clone-name>]' ):$( rigOutputs )" "1:yes:"
rigOp --session-git-clone "$rigSrc" one two
rigAssert "three words: the syntax error, nothing made" "$rigRc:$( rigIn "$rigErr" 'syntax is <source-tree> [<clone-name>]' ):$( rigOutputs )" "1:yes:"

echo "-- 2. the clone lands in the sandbox output folder, committed work only --"
rigOp --session-git-clone "$rigSrc"
rigAssert "exit 0, and the one line printed is the clone's path in the sandbox output folder" "$rigRc:$rigOut" "0:$rigClone"
rigAssert "it holds the committed work: the same HEAD and the committed file" "$( rigGit -C "$rigClone" rev-parse HEAD ):$( cat "$rigClone/a.txt" 2> /dev/null )" "$rigSrcHead:seed"
rigAssert "and not the file the source tree has not committed" "$( rigIsThere "$rigClone/a.txt" ):$( rigIsThere "$rigClone/dirty.txt" )" present:absent
rigAssert "its origin is the source tree, read for fetch" "$( rigGit -C "$rigClone" config --get remote.origin.url )" "$rigSrc"
rigAssert "it commits as the member, not as the account of whoever runs it" "$( rigGit -C "$rigClone" config --get user.name ):$( rigGit -C "$rigClone" config --get user.email )" "rig-a:rig-a@magic-team.invalid"
rigAssert "the notice says it holds committed work only" "$( rigIn "$rigErr" 'committed work only' )" yes

echo "-- 3. a push from the clone is refused --"
rigGit -C "$rigClone" commit -q --allow-empty -m work
rigClonedWork="$( rigGit -C "$rigClone" rev-parse HEAD )"
rigPushRc=0 ; rigGit -C "$rigClone" push > "$rigTmp/push.out" 2>&1 || rigPushRc=$?
rigAssert "git push is refused" "$( rigIsThere "$rigClone/.git" ):$( [ "$rigPushRc" != 0 ] && printf refused || printf pushed )" present:refused
rigPushRc=0 ; rigGit -C "$rigClone" push origin HEAD:refs/heads/rig-branch > "$rigTmp/push.out" 2>&1 || rigPushRc=$?
rigAssert "git push origin <ref> is refused" "$( rigIsThere "$rigClone/.git" ):$( [ "$rigPushRc" != 0 ] && printf refused || printf pushed )" present:refused
rigAssert "the source tree's refs are as they were" "$( rigIsThere "$rigClone/.git" ):$( rigGit -C "$rigSrc" for-each-ref ; rigGit -C "$rigOther" for-each-ref )" "present:$rigRefsBefore"
rigAssert "the push address is the refusing one" "$( rigIn "$( rigGit -C "$rigClone" config --get remote.origin.pushurl )" '/dev/null/' )" yes
rigGit clone -q "$rigCtl" "$rigTmp/ctl-clone"
rigGit -C "$rigTmp/ctl-clone" -c user.name=rig -c user.email=rig@rig.invalid commit -q --allow-empty -m ctl
rigGit -C "$rigTmp/ctl-clone" push -q origin HEAD:refs/heads/ctl-branch > "$rigTmp/push.out" 2>&1
rigAssert "control: the same push from a plain clone of a control tree lands" "$( rigGit -C "$rigCtl" rev-parse --verify -q refs/heads/ctl-branch > /dev/null && printf landed || printf absent )" landed

echo "-- 4. no object file is hard-linked to the source --"
rigAssert "the clone has none" "$( rigIsThere "$rigClone/.git/objects" ):$( rigLinks "$rigClone" )" present:0
rigGit clone -q "$rigOther" "$rigTmp/ctl-links"
rigAssert "control: a plain local clone has some, so the row can fail" "$( [ "$( rigLinks "$rigTmp/ctl-links" )" -gt 0 ] && printf some || printf none )" some

echo "-- 5. a tree that is no source tree is refused --"
rigList="$( rigOutputs )"
rigOp --session-git-clone "$rigPlain"
rigAssert "a repository outside the source roots: refused, nothing made" "$rigRc:$( rigIn "$rigErr" 'is not in a source tree' ):$( rigOutputs )" "1:yes:$rigList"
rigOp --session-git-clone "$rigClone" other-name
rigAssert "the clone itself, a tree of the sandbox: refused" "$rigRc:$( rigIn "$rigErr" 'is not in a source tree' ):$( rigOutputs )" "1:yes:$rigList"
rigOp --session-git-clone "$rigTmp/missing-folder"
rigAssert "a path that is not there: refused" "$rigRc:$( rigIn "$rigErr" 'is not in a source tree' ):$( rigOutputs )" "1:yes:$rigList"

echo "-- 6. the name is one bare path segment --"
for rigName in '../x' 'a/b' '-x' '' 'a b' ; do
	rigOp --session-git-clone "$rigSrc" "$rigName"
	rigAssert "name '$rigName': refused as a name, nothing made" "$rigRc:$( rigIn "$rigErr" 'the clone name' ):$( rigOutputs ):$( rigIsThere "$rigSandbox/x" )" "1:yes:$rigList:absent"
done

echo "-- 7. the same name again --"
rigOp --session-git-clone "$rigSrc"
rigAssert "the same name from the same source: the clone as it is, with its own work" "$rigRc:$rigOut:$( rigIn "$rigErr" 'already there' ):$( rigGit -C "$rigClone" rev-parse HEAD )" "0:$rigClone:yes:$rigClonedWork"
rigOp --session-git-clone "$rigOther" rig.pkg
rigAssert "the name taken by a clone of another source: refused, the occupant untouched" "$rigRc:$( rigIn "$rigErr" "$rigClone" ):$( rigGit -C "$rigClone" config --get remote.origin.url )" "1:yes:$rigSrc"

echo "-- 8. a clone that fails leaves nothing --"
rigOp --session-git-clone "$rigWs/source/notarepo"
rigAssert "a folder of a source root that is no repository: exit 1, git named, no folder" "$rigRc:$( rigIn "$rigErr" 'git could not clone' ):$( rigIsThere "$rigSandbox/output/notarepo" ):$( rigOutputs )" "1:yes:absent:$rigList"
rigOp --session-git-clone "$rigWs/source/nothere"
rigAssert "a path of a source root that is not there: exit 1, git named, no folder" "$rigRc:$( rigIn "$rigErr" 'git could not clone' ):$( rigIsThere "$rigSandbox/output/nothere" ):$( rigOutputs )" "1:yes:absent:$rigList"

echo "-- 9. locked to the session, and never into a source tree --"
rigMember="" ; rigOp --session-git-clone "$rigOther" ; unset rigMember
rigAssert "from no member's session: refused, nothing made" "$rigRc:$( rigIn "$rigErr" "a call from no member's session" ):$( rigOutputs )" "1:yes:$rigList"
rigSandboxRoot="" ; rigOp --session-git-clone "$rigOther" ; unset rigSandboxRoot
rigAssert "from a call with no sandbox: refused, nothing made" "$rigRc:$( rigIn "$rigErr" 'belongs to no spawned session' ):$( rigOutputs )" "1:yes:$rigList"
rigSandboxRoot="$rigWs/source/sbx" ; rigOp --session-git-clone "$rigOther" ; unset rigSandboxRoot
rigAssert "a sandbox that lies inside a source tree: refused, nothing made" "$rigRc:$( rigIn "$rigErr" 'lies in a source tree' ):$( rigIsThere "$rigWs/source/sbx" )" "1:yes:absent"

echo "-- 10. the clone is listed once in the manifest of the sandbox --"
rigAssert "after the refusals and the second call: one line, the clone and its source" "$( awk -F '\t' '{ print $1 ":" $2 ; }' "$rigManifest" 2> /dev/null )" "rig.pkg:$rigSrc"
rigOp --session-git-clone "$rigOther"
rigAssert "a second clone: its path, and a second line" "$rigRc:$rigOut:$( awk -F '\t' '{ print $1 ":" $2 ; }' "$rigManifest" 2> /dev/null | tr '\n' ' ' )" "0:$rigSandbox/output/other.pkg:rig.pkg:$rigSrc other.pkg:$rigOther "

echo "-- 11. a minted root session: its shell carries the session and its sandbox, and no member --"
## The session is made by the RootSession tool's own writer, as a server mints one for a member; the call then carries what a served call carries.
mkdir -p "$rigTmp/rootscratch"
rigRootId="$( env -i HOME="$rigHome" PATH="$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsTools.RootSession.decl.include" && AgentsToolsRootSessionServe "$1" "$$" mint "" "" rig-b' _ "$rigTmp/rootscratch" | awk '$1 == "SESSION:" { print $2 ; }' )"
rigRootBox="$rigWs/.local/agents/spawned/$rigRootId"
rigMember="" ; rigSpawnId="$rigRootId" ; rigSandboxRoot="$rigRootBox"
rigOp --session-git-clone "$rigOther" root-probe
rigAssert "the clone is made in the session's sandbox, and its path is the one line printed" "$rigRc:$rigOut" "0:$rigRootBox/output/root-probe"
rigAssert "it commits as the member the session names" "$( rigGit -C "$rigRootBox/output/root-probe" config --get user.name ):$( rigGit -C "$rigRootBox/output/root-probe" config --get user.email )" "rig-b:rig-b@magic-team.invalid"
rigOp --session-git-clone --team-member rig-b "$rigOther" named-member
rigAssert "the same member named by --team-member agrees with the session: the clone is made" "$rigRc:$rigOut" "0:$rigRootBox/output/named-member"
rigSpawnId="rig-no-record" ; rigSandboxRoot="$rigTmp/sandbox-no-record"
rigOp --session-git-clone "$rigOther" no-member-anywhere
rigAssert "control: no member in the environment, none in a record, none named: refused, nothing made" "$rigRc:$( rigIn "$rigErr" "a call from no member's session" ):$( rigIsThere "$rigTmp/sandbox-no-record" )" "1:yes:absent"
rigOp --session-git-clone --team-member rig-b "$rigOther" named-member
rigAssert "control: a member only named, with no record, is the console naming a member: refused by the common options, nothing made" "$rigRc:$( rigIn "$rigErr" 'never as another member' ):$( rigIsThere "$rigTmp/sandbox-no-record" )" "1:yes:absent"
unset rigMember rigSpawnId rigSandboxRoot

echo "-- 12. the source trees are as they were --"
rigAssert "every file of both, git files included, byte for byte, after two clones were made" "$( rigIsThere "$rigClone/.git" ):$( rigSnap "$rigSrc" "$rigOther" )" "present:$rigSnapBefore"
rigAssert "and their refs" "$( rigIsThere "$rigClone/.git" ):$( rigGit -C "$rigSrc" for-each-ref ; rigGit -C "$rigOther" for-each-ref )" "present:$rigRefsBefore"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ SESSION GIT CLONE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'SESSION_GIT_CLONE: OK (%d assertions, offline)\n' "$rigPassCount"
