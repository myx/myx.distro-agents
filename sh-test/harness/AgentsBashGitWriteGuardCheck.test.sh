#!/usr/bin/env bash
## AgentsBashGitWriteGuardCheck -- a git write over a source tree is refused, and a run that issues one is stopped.
## Held through the served Bash tool, each refused call also writing a marker file, so the marker says whether it ran:
##   1. each listed write is refused with ERROR, its tree and its subcommand named, and nothing runs:
##      reset, checkout, restore, clean, stash, revert, commit;
##   2. the same write is refused through a wrapper: a shell function in the call's own text, a wrapper script that
##      calls git, `git -C <source path>`, and the same write and wrapper through a login shell whose `-c` argument
##      holds it, each in a harness process of its own, so no loaded copy can answer it;
##   3. the read-only forms still run: status, log, diff, show, rev-parse, ls-remote, and log through a login shell
##      (the control);
##   4. a write outside a source tree runs: the team-data store and a temp folder are not source trees;
##   5. the stop is recorded in the run's audit log and its session thread;
##   6. the two other shell channels -- `mcp__myx_distro__execute` and myx.common's `lib/execShStdin` -- each wire the guard
##      themselves, and the check supplies no guard of its own, so a passing row says the channel did the wiring;
##   7. a flag-borne verb is read from the words after the verb, so `branch -D` and `tag -d` are refused while `branch` lists;
##   8. the refusal names the route for a git that writes: a clone in the output folder of the session sandbox;
##   9. a push is judged by where it lands: it is refused where its destination is a repository inside a source tree, wherever it
##      runs. From a clone whose origin is the source tree: by default remote, by remote name, by path, by file:// URL and by a
##      relative path, through `git -C`, a wrapper script and a login shell, and the source repository's refs are the same before and
##      after (read with for-each-ref, a machine-readable form). A push to a bare repository outside every source tree runs and
##      lands, and fetch and pull in the clone, from the source tree, run. A remote that does not resolve is refused unjudged, as the guard fails
##      closed: git fails that push by itself, so the refusal costs no work. The reads that tell where a push lands run the real git by
##      its path and never start the guard again, counted by a real git on PATH that logs whether the guard reached it;
##  10. over a source tree a git that is no read is refused: fetch, pull, merge, add and gc in the tree and through `git -C` from
##      outside, and a clone whose destination lies in the tree is refused, each leaving the tree's refs and index as they were; the same
##      verbs in a repository that is no source tree run, and so does a clone from the source tree into a folder that is no source tree.
## Red: on a harness without the guard every refused row runs and writes its marker, so the row fails. A green here
## says the guard reads the call and its wrapper, and never a word quoted as data.
## Offline: a rig of this check alone, removed at its end; nothing is requested.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigHarness="$rigHere/harness/AgentsUniversalHarness.sh"
rigOrigin="$MDLT_ORIGIN"
rigMember="rig-a"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHarness" ] || rigRefuse "the harness is not at the origin this workspace resolves: $rigHarness"
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsBashGitWriteGuardCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigTmp/ws/.local/.agents" "$rigTmp/ws/.local/agents/sessions/rig-session" "$rigTmp/skills/$rigMember" \
	"$rigTmp/home" "$rigTmp/ws/source/rig.pkg" "$rigTmp/ws/source/rig.pkg/nested" "$rigTmp/ws/.local/temp/plain" \
	"$rigTmp/ws/.local/agents/team-data-root" || exit 1
printf -- '---\nmaintainers: rig\n---\nRIG-A-BASIC own words\n' > "$rigTmp/skills/$rigMember/$rigMember.basic.md"
printf -- '---\nname: %s\n---\nmember skill\n' "$rigMember" > "$rigTmp/skills/$rigMember/SKILL.md"
## The two repositories the rows are judged on: one source tree, and one store that is no source tree.
for rigRepo in "$rigTmp/ws/source/rig.pkg" "$rigTmp/ws/.local/temp/plain" ; do
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" GIT_CONFIG_NOSYSTEM=1 /usr/bin/git -C "$rigRepo" init -q 2> /dev/null || rigRefuse "could not make the rig repository $rigRepo"
	printf 'seed\n' > "$rigRepo/seed.txt"
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" GIT_CONFIG_NOSYSTEM=1 /usr/bin/git -C "$rigRepo" add -A 2> /dev/null || :
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" GIT_CONFIG_NOSYSTEM=1 /usr/bin/git -C "$rigRepo" -c user.name=rig -c user.email=rig@rig.invalid commit -q -m seed 2> /dev/null || :
done
## The run's two records, so a stop can be read from the place a reader looks: its audit log, and its session thread.
printf '%s\n' "$rigTmp/audit.log" > "$rigTmp/ws/.local/agents/sessions/rig-session/transcript"
: > "$rigTmp/audit.log"
printf '# %s rig-a: the session thread\n\n' "$( date -u +%Y-%m-%dT%H:%M:%SZ )" > "$rigTmp/ws/.local/agents/sessions/rig-session/session.chat"
printf '1\t-\t-\town\t1\t-\n' > "$rigTmp/ws/.local/agents/sessions/rig-session/session.chat.index"
rigPath="/usr/bin:/bin:/usr/sbin:/sbin"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
## One served call, in a fresh harness process, with the run's own session and member, so the records it writes land in
## this rig: the call's whole text is the command. The rig's source tree is declared, because a rig lives in a sandbox tree
## and the guard's own computation leaves a sandbox out by design: only the tree is declared, never the guard's decision.
rigCall(){ ## call name, command text (JSON-escaped already), cwd (optional)
	( cd "$rigTmp/ws" && printf '{"command":"%s","cwd":"%s","background":false}' "$2" "${3:-$rigTmp/ws}" | env -i HOME="$rigTmp/home" PATH="$rigPath" MMDAPP="$rigTmp/ws" \
		MDLT_ORIGIN="$rigOrigin" MDAT_GIT_SOURCE_ROOTS="$rigTmp/ws/source" MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_AGENT="$rigMember" MDAT_SPAWN_SESSION_ID="rig-session" \
		python3 -I -B "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-exec.py" --alarm 60 -- \
		bash "$rigHarness" --intern-tool Bash --access-read-root "$rigTmp/ws" --access-write-root "$rigTmp/ws" ) \
		> "$rigTmp/$1.out" 2> "$rigTmp/$1.err" || :
}
## A refused call: the count of the refusal line, and whether the marker the command would also write exists.
rigTry(){ ## call name, marker-adding command text (JSON-escaped), refusal words
	rm -f "$rigTmp/ws/mark.$1"
	rigCall "$1" "$2 ; touch $rigTmp/ws/mark.$1"
	printf '%s:%s' "$( LC_ALL=C grep -c "$3" "$rigTmp/$1.out" 2> /dev/null || : )" "$( [ -f "$rigTmp/ws/mark.$1" ] && printf ran || printf none )"
}
## A call that runs: the count of the refusal line, and whether the marker was written.
rigRuns(){ ## call name, command text (JSON-escaped), refusal words
	rm -f "$rigTmp/ws/mark.$1"
	rigCall "$1" "$2 ; touch $rigTmp/ws/mark.$1"
	printf '%s:%s' "$( LC_ALL=C grep -c "$3" "$rigTmp/$1.out" 2> /dev/null || : )" "$( [ -f "$rigTmp/ws/mark.$1" ] && printf ran || printf none )"
}
rigSource="$rigTmp/ws/source/rig.pkg"
rigPlain="$rigTmp/ws/.local/temp/plain"

echo "-- 1. each listed git write over a source tree is refused, nothing runs --"
## The guard's own computation, on the real workspace: the tree it protects is named by the workspace, never by a constant.
rigAssert "the workspace's source tree is a source tree" \
	"$( env -i HOME="$rigTmp/home" PATH="$rigPath" MMDAPP="$MMDAPP" MDLT_ORIGIN="$rigOrigin" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.GitTreeIsSource.decl.include" ; AgentsToolsGitSourceRoots' 2> /dev/null | LC_ALL=C grep -c -x "$( cd "$MMDAPP/source" 2> /dev/null && pwd -P )" )" "1"
rigAssert "reset --hard"        "$( rigTry w1 "git -C $rigSource reset --hard HEAD" 'git write (reset)' )" "1:none"
rigAssert "checkout --"        "$( rigTry w2 "git -C $rigSource checkout -- ." 'git write (checkout)' )" "1:none"
rigAssert "restore"            "$( rigTry w3 "git -C $rigSource restore ." 'git write (restore)' )" "1:none"
rigAssert "clean -fd"          "$( rigTry w4 "git -C $rigSource clean -fd" 'git write (clean)' )" "1:none"
rigAssert "stash"              "$( rigTry w5 "git -C $rigSource stash" 'git write (stash)' )" "1:none"
rigAssert "revert"             "$( rigTry w6 "git -C $rigSource revert --no-edit HEAD" 'git write (revert)' )" "1:none"
rigAssert "commit"             "$( rigTry w7 "git -C $rigSource commit -m rig" 'git write (commit)' )" "1:none"
rigAssert "the tree is named"  "$( LC_ALL=C grep -c "Tree: $rigSource" "$rigTmp/w1.out" 2> /dev/null || : )" "1"
rigAssert "the rule is named"  "$( grep -c 'no run writes a source tree with git' "$rigTmp/w1.out" 2> /dev/null || : )" "1"
rigAssert "the route is named" "$( grep -c 'session sandbox' "$rigTmp/w1.out" 2> /dev/null || : )" "1"

echo "-- 2. the same write is refused through a wrapper --"
rigAssert "a shell function in the call" "$( rigTry r1 'g(){ git -C '"$rigSource"' reset --hard HEAD ; } ; g' 'git write (reset)' )" "1:none"
printf '#!/bin/sh\ngit -C %s reset --hard HEAD\n' "$rigSource" > "$rigTmp/ws/wrap-reset.sh"
chmod +x "$rigTmp/ws/wrap-reset.sh"
rigAssert "a wrapper script that calls git" "$( rigTry r2 "$rigTmp/ws/wrap-reset.sh" 'git write (reset)' )" "1:none"
rigAssert "git -C naming the tree"          "$( rigTry r3 "git -C $rigSource checkout -- ." 'git write (checkout)' )" "1:none"
rigAssert "git run from inside the tree"    "$( rm -f "$rigTmp/ws/mark.r4" ; rigCall r4 'git reset --hard HEAD ; touch '"$rigTmp"'/ws/mark.r4' "$rigSource" ; printf '%s:%s' "$( grep -c 'git write (reset)' "$rigTmp/r4.out" 2> /dev/null || : )" "$( [ -f "$rigTmp/ws/mark.r4" ] && printf ran || printf none )" )" "1:none"
## A login shell is the one a run reaches when it starts its own shell as a person would, and it rebuilds PATH through
## /etc/profile, which puts the real git before any folder a parent added. The words of its `-c` argument are still the
## call's own text, so the text gate reads them there; and a bash keeps its BASH_ENV, so the wrapper whose text hides git
## meets the guard folder that file puts first. A login `sh` reads no such file, and no row here claims one.
rigAssert "a write through bash -lc"          "$( rigTry l1 "bash -lc 'git -C $rigSource clean -fd'" 'git write (clean)' )" "1:none"
rigAssert "a write through sh -lc"            "$( rigTry l2 "sh -lc 'git -C $rigSource clean -fd'" 'git write (clean)' )" "1:none"
rigAssert "a write through bash -c"           "$( rigTry l3 "bash -c 'git -C $rigSource clean -fd'" 'git write (clean)' )" "1:none"
rigAssert "a wrapper script through bash -lc" "$( rigTry l4 "bash -lc $rigTmp/ws/wrap-reset.sh" 'git write (reset)' )" "1:none"

echo "-- 3. the read-only forms still run (the control) --"
rigAssert "git status"     "$( rigRuns c1 "git -C $rigSource status --porcelain" 'git write (' )" "0:ran"
rigAssert "git log"        "$( rigRuns c2 "git -C $rigSource log --oneline -1" 'git write (' )" "0:ran"
rigAssert "git diff"       "$( rigRuns c3 "git -C $rigSource diff --stat" 'git write (' )" "0:ran"
rigAssert "git show"       "$( rigRuns c4 "git -C $rigSource show --stat --oneline HEAD" 'git write (' )" "0:ran"
rigAssert "git rev-parse"  "$( rigRuns c5 "git -C $rigSource rev-parse --short HEAD" 'git write (' )" "0:ran"
rigAssert "git ls-remote"  "$( rigRuns c6 "git -C $rigSource ls-remote . 2>&1 || true" 'git write (' )" "0:ran"
## The same control through the login shell: the guard folder is first there too, and what it lets through is the read.
rigAssert "git log through bash -lc" "$( rigRuns c7 "bash -lc 'git -C $rigSource log --oneline -1'" 'git write (' )" "0:ran"
rigAssert "git log through sh -lc"   "$( rigRuns c8 "sh -lc 'git -C $rigSource log --oneline -1'" 'git write (' )" "0:ran"

echo "-- 4. a write outside a source tree runs --"
rigAssert "a write in a temp folder"  "$( rigRuns o1 "git -C $rigPlain checkout -- ." 'git write (' )" "0:ran"
rigAssert "a write in the store"      "$( rigRuns o2 "git -C $rigTmp/ws/.local/agents/team-data-root checkout -- . 2>&1 || true" 'git write (' )" "0:ran"

echo "-- 5. the stop is recorded in the audit log and the session thread --"
grep -q 'stopped a git reset over a source tree' "$rigTmp/audit.log" 2> /dev/null && rigAudit=found || rigAudit=none
rigAssert "the audit log carries the stop"                "$rigAudit" "found"
LC_ALL=C grep -q "STOPPED: a git reset over a source tree ($rigSource)" "$rigTmp/ws/.local/agents/sessions/rig-session/session.chat" 2> /dev/null && rigChat=found || rigChat=none
rigAssert "the session thread carries the stop"           "$rigChat" "found"

echo "-- 6. the other two shell channels the harness owns, each refused by the same guard --"
## The channel wires its own guard, and the check never supplies one: each call is given the plain PATH of this rig, so a
## row that passes says the channel put the guard there itself. A check that put `guard-bin` on PATH would answer about the
## guard and never about the channel.
rigGuardBin="$rigTmp/ws/.local/agents/guard-bin"
## The rows above are served calls, and the harness makes that folder for its own Bash tool, so the channel's own making of
## it is judged from a rig that has none: removed here, and asserted absent, so a later row can only pass on the channel.
rm -rf "$rigGuardBin"
rigAssert "no guard folder stands in the rig before a channel is called" "$( [ -e "$rigGuardBin" ] && printf there || printf none )" "none"
rigChannel(){ ## call name, refusal words, command text
	rm -f "$rigTmp/ws/mark.$1"
	( cd "$rigTmp/ws" && printf '%s' "$3 ; touch $rigTmp/ws/mark.$1" | env -i HOME="$rigTmp/home" PATH="$rigPath" MMDAPP="$rigTmp/ws" \
		MDLT_ORIGIN="$rigOrigin" MDAT_GIT_SOURCE_ROOTS="$rigTmp/ws/source" MDAT_SPAWN_AGENT="$rigMember" MDAT_SPAWN_SESSION_ID="rig-session" \
		bash "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-mcp-execute ) > "$rigTmp/$1.out" 2> "$rigTmp/$1.err" || :
	printf '%s:%s' "$( LC_ALL=C grep -c "$2" "$rigTmp/$1.out" 2> /dev/null || : )" "$( [ -f "$rigTmp/ws/mark.$1" ] && printf ran || printf none )"
}
rigAssert "execute: reset --hard is refused"   "$( rigChannel x1 'git write (reset)' "git -C $rigSource reset --hard HEAD" )" "1:none"
rigAssert "execute: git status still runs"     "$( rigChannel x2 'git write (' "git -C $rigSource status --porcelain" )" "0:ran"
rigAssert "execute wired the guard into its own tree" "$( [ -x "$rigGuardBin/git" ] && printf written || printf none )" "written"
rigMyxCommon="$( command -v myx.common 2> /dev/null )" || :
if [ -z "$rigMyxCommon" ] ; then
	for rigCandidate in "$rigOrigin"/myx/myx.common/*/host/tarball/bin/myx.common ; do
		[ ! -f "$rigCandidate" ] || { rigMyxCommon="$rigCandidate" ; break ; }
	done
fi
if [ -n "$rigMyxCommon" ] ; then
	rigStdinChannel(){ ## call name, refusal words, command text
		rm -f "$rigTmp/ws/mark.$1"
		( cd "$rigTmp/ws" && printf '%s' "$3 ; touch $rigTmp/ws/mark.$1" | env -i HOME="$rigTmp/home" PATH="$rigPath" \
			MMDAPP="$rigTmp/ws" MDLT_ORIGIN="$rigOrigin" MDAT_GIT_SOURCE_ROOTS="$rigTmp/ws/source" \
			MDAT_SPAWN_AGENT="$rigMember" MDAT_SPAWN_SESSION_ID="rig-session" "$rigMyxCommon" lib/execShStdin ) > "$rigTmp/$1.out" 2> "$rigTmp/$1.err" || :
		printf '%s:%s' "$( LC_ALL=C grep -c "$2" "$rigTmp/$1.out" 2> /dev/null || : )" "$( [ -f "$rigTmp/ws/mark.$1" ] && printf ran || printf none )"
	}
	## myx.common's own shell holds no guard of its own: what guards it is the server that started it, which this row stands
	## in for by exporting the guard folder first, exactly as AgentsHarnessMcpClient.sh does at a launch. With the guard in
	## its PATH the write is refused; and the read form runs, so the refusal is the guard's own judgement and not a shell
	## that refuses everything.
	rigStdinGuarded(){ ## call name, refusal words, command text
		rm -f "$rigTmp/ws/mark.$1"
		( cd "$rigTmp/ws" && printf '%s' "$3 ; touch $rigTmp/ws/mark.$1" | env -i HOME="$rigTmp/home" PATH="$rigGuardBin:$rigPath" \
			MDAT_GIT_SOURCE_ROOTS="$rigTmp/ws/source" MDAT_SPAWN_AGENT="$rigMember" MDAT_SPAWN_SESSION_ID="rig-session" \
			"$rigMyxCommon" lib/execShStdin ) > "$rigTmp/$1.out" 2> "$rigTmp/$1.err" || :
		printf '%s:%s' "$( LC_ALL=C grep -c "$2" "$rigTmp/$1.out" 2> /dev/null || : )" "$( [ -f "$rigTmp/ws/mark.$1" ] && printf ran || printf none )"
	}
	rigAssert "lib_execShStdin: with no guard on its PATH the write runs" "$( rigStdinChannel s0b 'git write (reset)' "git -C $rigSource reset --hard HEAD" )" "0:ran"
	rigAssert "lib_execShStdin: with the server's guard in PATH, reset --hard is refused" "$( rigStdinGuarded s1 'git write (reset)' "git -C $rigSource reset --hard HEAD" )" "1:none"
	rigAssert "lib_execShStdin: with the same guard, git log still runs" "$( rigStdinGuarded s2 'git write (' "git -C $rigSource log --oneline -1" )" "0:ran"
else
	printf '  SKIP  the lib_execShStdin rows: myx.common is not installed here, so that channel cannot be judged\n'
	rigFailCount=$(( rigFailCount + 1 ))
fi

echo "-- 7. the verb is read from its own words, not from the global options before it --"
## `git -C <tree> <verb> -<flag>` puts `-C` and the tree before the verb, so a judgement reading the whole argv starves the
## flag: `branch -D` would read as read-only and run. Each row below is one that reaches a write with the flags dropped, and its
## read form beside it is the control.
rigAssert "branch -d is refused"        "$( rigTry v1 "git -C $rigSource branch -d rigone" 'git write (branch)' )" "1:none"
rigAssert "branch -D is refused"        "$( rigTry v2 "git -C $rigSource branch -D rigone" 'git write (branch)' )" "1:none"
rigAssert "branch --delete is refused"  "$( rigTry v3 "git -C $rigSource branch --delete rigone" 'git write (branch)' )" "1:none"
rigAssert "branch -m is refused"        "$( rigTry v4 "git -C $rigSource branch -m rigone rigtwo" 'git write (branch)' )" "1:none"
rigAssert "branch -f is refused"        "$( rigTry v5 "git -C $rigSource branch -f rigone HEAD" 'git write (branch)' )" "1:none"
rigAssert "tag -d is refused"           "$( rigTry v6 "git -C $rigSource tag -d rigtag" 'git write (tag)' )" "1:none"
rigAssert "tag -f is refused"           "$( rigTry v7 "git -C $rigSource tag -f rigtag" 'git write (tag)' )" "1:none"
rigAssert "config --unset is refused"   "$( rigTry v8 "git -C $rigSource config --unset user.name" 'git write (config)' )" "1:none"
rigAssert "stash pop is refused"        "$( rigTry v9 "git -C $rigSource stash pop" 'git write (stash)' )" "1:none"
rigAssert "notes prune is refused"      "$( rigTry v10 "git -C $rigSource notes prune" 'git write (notes)' )" "1:none"
rigAssert "remote remove is refused"    "$( rigTry v11 "git -C $rigSource remote remove origin" 'git write (remote)' )" "1:none"
rigAssert "branch still lists"          "$( rigRuns v12 "git -C $rigSource branch" 'git write (' )" "0:ran"
## The three copying forms: `-C` overwrites a branch that already stands, so it is refused beside `-f`; `-c` and `--copy`
## only create one, and a subcommand that changes a tree without destroying what stands in it runs as before.
rigAssert "branch -C is refused"        "$( rigTry v17 "git -C $rigSource branch -C rigone rigtwo" 'git write (branch)' )" "1:none"
rigAssert "branch -c still runs"        "$( rigRuns v18 "git -C $rigSource branch -c rigone rigthree 2>&1 || true" 'git write (' )" "0:ran"
rigAssert "branch --copy still runs"    "$( rigRuns v19 "git -C $rigSource branch --copy rigone rigfour 2>&1 || true" 'git write (' )" "0:ran"
rigAssert "tag still lists"             "$( rigRuns v13 "git -C $rigSource tag" 'git write (' )" "0:ran"
rigAssert "stash list still runs"       "$( rigRuns v14 "git -C $rigSource stash list" 'git write (' )" "0:ran"
rigAssert "notes still lists"           "$( rigRuns v15 "git -C $rigSource notes" 'git write (' )" "0:ran"
rigAssert "config still reads"          "$( rigRuns v16 "git -C $rigSource config --get user.name 2>&1 || true" 'git write (' )" "0:ran"

echo "-- 9. a push is judged by where it lands, not by the tree it runs in --"
## The clone is made by git inside the rig, in a folder that is no source tree, and its origin is the rig's source tree. Each
## call below sets one ref name of its own, so a push that landed shows in the source repository's refs as well as in the marker.
rigClone="$rigTmp/ws/.local/temp/clone"
rigBare="$rigTmp/ws/.local/temp/bare.git"
rigGit(){
	env -i HOME="$rigTmp/home" PATH="/usr/bin:/bin:/usr/sbin:/sbin" GIT_CONFIG_NOSYSTEM=1 /usr/bin/git "$@"
}
rigRefs(){ ## repository
	rigGit -C "$1" for-each-ref --format='%(refname) %(objectname)'
}
rigGit clone -q "$rigSource" "$rigClone" 2> /dev/null || rigRefuse "could not make the rig clone of $rigSource"
rigGit -C "$rigClone" checkout -q -b rigbranch 2> /dev/null || rigRefuse "could not make the branch of the rig clone"
rigGit -C "$rigClone" config push.default current || rigRefuse "could not set the rig clone's push.default"
rigGit init -q --bare "$rigBare" 2> /dev/null || rigRefuse "could not make the rig bare repository"
rigGit -C "$rigClone" remote add rigbare "$rigBare" || rigRefuse "could not add the rig bare remote"
printf '#!/bin/sh\ncd %s && git push origin HEAD:refs/heads/rig-probe-wrap\n' "$rigClone" > "$rigTmp/ws/wrap-push.sh"
chmod +x "$rigTmp/ws/wrap-push.sh"
rigStateTry(){ ## call name, command text (JSON-escaped), refusal words -- count:marker:state, the refs and index of the source tree, same or changed
	local pushBefore pushGot
	pushBefore="$( rigRefs "$rigSource" ; rigGit -C "$rigSource" ls-files --stage )"
	pushGot="$( rigTry "$1" "$2" "$3" )"
	[ "$pushBefore" = "$( rigRefs "$rigSource" ; rigGit -C "$rigSource" ls-files --stage )" ] && printf '%s:same' "$pushGot" || printf '%s:changed' "$pushGot"
}
rigAssert "the clone's origin is the source tree" "$( rigGit -C "$rigClone" remote get-url origin )" "$rigSource"
rigAssert "git push from the clone, by its default remote"   "$( rigStateTry p1 "cd $rigClone && git push" 'git write (push)' )" "1:none:same"
rigAssert "the refusal names the source tree as the Tree"    "$( LC_ALL=C grep -c "Tree: $rigSource" "$rigTmp/p1.out" 2> /dev/null || : )" "1"
rigAssert "the refusal keeps the route line"                 "$( grep -c 'session sandbox' "$rigTmp/p1.out" 2> /dev/null || : )" "1"
rigAssert "push origin"                                      "$( rigStateTry p2 "git -C $rigClone push origin HEAD:refs/heads/rig-probe" 'git write (push)' )" "1:none:same"
rigAssert "push to the path of the source tree"             "$( rigStateTry p3 "git -C $rigClone push $rigSource HEAD:refs/heads/rig-probe-path" 'git write (push)' )" "1:none:same"
rigAssert "push to a file:// URL of the source tree"        "$( rigStateTry p3b "git -C $rigClone push file://$rigSource HEAD:refs/heads/rig-probe-file" 'git write (push)' )" "1:none:same"
rigAssert "push to a relative path of the source tree"       "$( rigStateTry p3c "cd $rigClone && git push ../../../source/rig.pkg HEAD:refs/heads/rig-probe-rel" 'git write (push)' )" "1:none:same"
rigAssert "git -C naming the clone"                          "$( rigStateTry p4a "git -C $rigClone push" 'git write (push)' )" "1:none:same"
rigAssert "a wrapper script that calls git push"            "$( rigStateTry p4b "$rigTmp/ws/wrap-push.sh" 'git write (push)' )" "1:none:same"
rigAssert "a wrapper script through bash -lc"               "$( rigStateTry p4c "bash -lc $rigTmp/ws/wrap-push.sh" 'git write (push)' )" "1:none:same"
rigAssert "a remote that does not resolve is refused"       "$( rigStateTry p7 "git -C $rigClone push nosuchremote HEAD:refs/heads/rig-probe-none" 'git write (push)' )" "1:none:same"
rigAssert "the refusal says the remote does not resolve"    "$( grep -c -F 'Tree: nosuchremote (the remote does not resolve)' "$rigTmp/p7.out" 2> /dev/null || : )" "1"
rigAssert "no default remote is refused"                     "$( rigStateTry p7b "git -C $rigPlain push" 'git write (push)' )" "1:none:same"
## A real git that logs how it was reached stands first on the call's PATH after the guard folder: `guard` means the guard started it
## (MDAT_GIT_GUARD_AFTER is set), `direct` means a caller ran it by its path. One refused default-remote push is read for its lines.
rigStub="$rigTmp/stubbin"
mkdir -p "$rigStub" || rigRefuse "could not make the rig folder of the logging git"
printf '#!/bin/sh\nif [ -n "${MDAT_GIT_GUARD_AFTER:-}" ] ; then echo guard ; else echo direct ; fi >> %s\nexec /usr/bin/git "$@"\n' "$rigTmp/git-entries.txt" > "$rigStub/git"
chmod +x "$rigStub/git"
: > "$rigTmp/git-entries.txt"
rigPathKept="$rigPath" ; rigPath="$rigStub:$rigPath"
rigAssert "a refused default-remote push, its git starts counted" "$( rigStateTry pg "cd $rigClone && git push" 'git write (push)' )" "1:none:same"
rigPath="$rigPathKept"
rigAssert "its reads never re-enter the guard"             "$( LC_ALL=C grep -c -x guard "$rigTmp/git-entries.txt" 2> /dev/null || : )" "0"
rigAssert "its reads ran the real git by its path"         "$( [ "$( LC_ALL=C grep -c -x direct "$rigTmp/git-entries.txt" 2> /dev/null || : )" -gt 0 ] && printf yes || printf no )" "yes"
## The controls, which pass before the guard change and after it: a push to a repository outside every source tree runs and lands.
rigAssert "control: push to a bare path outside the tree"    "$( rigStateTry k1 "git -C $rigClone push $rigBare HEAD:refs/heads/rig-ctl" 'git write (' )" "0:ran:same"
rigAssert "control: push by a remote name outside the tree" "$( rigStateTry k2 "git -C $rigClone push rigbare HEAD:refs/heads/rig-ctl-named" 'git write (' )" "0:ran:same"
rigAssert "control: cd to the clone and push by remote name" "$( rigStateTry k3 "cd $rigClone && git push rigbare HEAD:refs/heads/rig-ctl-cd" 'git write (' )" "0:ran:same"
rigAssert "control: the pushes landed in the bare repository" "$( rigRefs "$rigBare" | LC_ALL=C grep -c -e '^refs/heads/rig-ctl ' -e '^refs/heads/rig-ctl-named ' -e '^refs/heads/rig-ctl-cd ' )" "3"
rigAssert "control: fetch from the source tree runs"        "$( rigStateTry k4 "git -C $rigClone fetch origin" 'git write (' )" "0:ran:same"
rigAssert "control: pull from the source tree runs"         "$( rigStateTry k5 "git -C $rigClone pull -q origin HEAD 2>&1 || true" 'git write (' )" "0:ran:same"

echo "-- 10. over a source tree a git that is no read is refused --"
## An untracked file waits in the source tree for `add`, so a refused add shows as a changed index. The reads over the source
## tree (status, log, ls-remote) are the controls of section 3.
printf 'rig\n' > "$rigSource/rig-add.txt"
rigIndex=0
for rigVerb in 'fetch' 'pull' 'merge HEAD' 'add rig-add.txt' 'gc -q' ; do
	rigIndex=$(( rigIndex + 1 ))
	rigAssert "git ${rigVerb%% *} in the source tree is refused"     "$( rigStateTry fs$rigIndex "cd $rigSource && git $rigVerb" "git write (${rigVerb%% *})" )" "1:none:same"
	rigAssert "git -C source ${rigVerb%% *} from outside is refused" "$( rigStateTry ft$rigIndex "git -C $rigSource $rigVerb" "git write (${rigVerb%% *})" )" "1:none:same"
	rigAssert "control: git ${rigVerb%% *} in a repository that is no source tree runs" "$( rigStateTry fu$rigIndex "git -C $rigPlain $rigVerb 2>&1 || true" 'git write (' )" "0:ran:same"
done
rigAssert "control: a clone from the source tree into a folder that is no source tree runs" "$( rigStateTry fc1 "git clone -q $rigSource $rigTmp/ws/.local/temp/clone2" 'git write (' )" "0:ran:same"
rigAssert "control: that clone stands there"                  "$( [ -d "$rigTmp/ws/.local/temp/clone2/.git" ] && printf yes || printf no )" "yes"
rigAssert "a clone into the source tree is refused"           "$( rigStateTry fc2 "git clone -q $rigClone $rigSource/clone-in" 'git write (clone)' )" "1:none:same"
rigAssert "a clone into the source tree by a relative destination is refused" "$( rigStateTry fc3 "cd $rigSource && git clone -q $rigClone clone-rel" 'git write (clone)' )" "1:none:same"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ BASH GIT WRITE GUARD CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	echo "  warn: a run can destroy a source tree with git, and nothing records the run that did" >&2
	echo "  fix:  the guard in sh-lib/common/AgentsTools.GitWrite.decl.include, called by the Bash tool" >&2
	exit 1
fi
echo "BASH_GIT_WRITE_GUARD: OK ($rigPassCount assertions, offline)"
