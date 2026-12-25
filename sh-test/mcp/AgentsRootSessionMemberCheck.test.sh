#!/usr/bin/env bash
## Behavioural check on the member of a minted root session: `AgentsToolsRootSessionServe` mints a session with a member, and every operation that asks
## `AgentsToolsActingMemberInto` for the acting member sees that member, whether or not the mint could write the session's run record. Held:
##   1. the case: a mint whose server pid reads as no process writes no run record (the pid is a finished child, so the writer meets what it meets on a host that hides the process)
##   2. a member is resolved for that session by the helper, and `--session-git-clone` from it makes its clone as that member
##   3. control: an ordinary mint, its pid alive, still writes its record with the keys it always had, and its member resolves
##   4. control: an id that was never minted, and a session folder that holds no member, resolve no member
## Guards: sh-lib/mcp/AgentsTools.RootSession.decl.include, sh-lib/member/AgentsTools.ActingMember.decl.include.
## Offline: every path under one temp tree, no server and no network.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigSession="${rigHere%/sh-lib}/sh-scripts/DistroAgentsSession.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigHere/mcp/AgentsTools.RootSession.decl.include" ] || rigRefuse "the RootSession tool file is not at the origin this workspace resolves"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsRootSessionMemberCheck )" || exit 1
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
rigIsThere(){ ## path -- present or absent
	if [ -e "$1" ] ; then printf present ; else printf absent ; fi
}

rigWs="$rigTmp/ws" ; rigHome="$rigTmp/home" ; rigSkills="$rigTmp/skills" ; rigPath="/usr/bin:/bin:/usr/sbin:/sbin"
rigSrc="$rigWs/source/rig.pkg"
mkdir -p "$rigWs/.local/.agents" "$rigHome" "$rigSkills/magic-team" "$rigSkills/rig-b" "$rigWs/.local/agents/sessions/rig-plain" || rigRefuse "could not make the rig folders"
for rigMember in magic-team rig-b ; do printf 'rig\n' > "$rigSkills/$rigMember/$rigMember.basic.md" ; printf 'rig\n' > "$rigSkills/$rigMember/$rigMember.armed.md" ; done
rigGit(){ ## git as the rig runs it: no guard, no caller's configuration
	env -i HOME="$rigHome" PATH="$rigPath" GIT_CONFIG_NOSYSTEM=1 /usr/bin/git "$@"
}
mkdir -p "$rigSrc" && rigGit -C "$rigSrc" init -q && printf 'seed\n' > "$rigSrc/a.txt" && rigGit -C "$rigSrc" add -A \
	&& rigGit -C "$rigSrc" -c user.name=rig -c user.email=rig@rig.invalid commit -q -m seed || rigRefuse "could not make the rig repository"

rigMint(){ ## scratch folder name, server pid, member -- the id the RootSession writer made
	mkdir -p "$rigTmp/$1"
	env -i HOME="$rigHome" PATH="$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/mcp/AgentsTools.RootSession.decl.include" && AgentsToolsRootSessionServe "$1" "$2" mint "" "" "$3"' _ "$rigTmp/$1" "$2" "$3" \
		| awk '$1 == "SESSION:" { print $2 ; }'
}
rigActing(){ ## session id -- what the helper resolves for a call that carries that session and no member
	env -i HOME="$rigHome" PATH="$rigPath" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_SPAWN_SESSION_ID="$1" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/member/AgentsTools.ActingMember.decl.include" ; AgentsToolsActingMemberInto actingOut ; printf "%s" "$actingOut"'
}
rigKeys(){ ## record file -- the keys of its front matter, one line, the person's own line left out
	awk -F ': ' '$0 == "---" { fenceCount++ ; next ; } fenceCount == 1 && $1 != "for-member" { printf "%s ", $1 ; }' "$1"
}

echo "-- 1. the case: a server pid that reads as no process --"
( : ) &
rigDeadPid=$!
wait "$rigDeadPid"
rigAssert "the pid is a finished child: no start time, and no signal reaches it" "$( ps -o lstart= -p "$rigDeadPid" 2> /dev/null | awk 'NF { print "start" ; }' ):$( kill -0 "$rigDeadPid" 2> /dev/null && printf alive || printf gone )" ":gone"
rigDeadId="$( rigMint scratch-dead "$rigDeadPid" rig-b )"
rigAssert "the mint made a session, and its folder keeps its member" "$rigDeadId:$( cat "$rigWs/.local/agents/sessions/$rigDeadId/root-session.member" 2> /dev/null )" "$rigDeadId:rig-b"
rigAssert "and the writer, finding no start time, left no run record" "$( rigIsThere "$rigWs/.local/agents/spawned/$rigDeadId/$rigDeadId.spawn.md" )" absent

echo "-- 2. a member is resolved for it, and the clone is made as that member --"
rigAssert "the helper resolves the member the session was minted for" "$( rigActing "$rigDeadId" )" rig-b
rigBox="$rigWs/.local/agents/spawned/$rigDeadId"
( cd "$rigTmp" && env -i HOME="$rigHome" PATH="$rigPath" GIT_CONFIG_NOSYSTEM=1 MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_SKILLSET_ROOT="$rigSkills" \
	MDAT_GIT_SOURCE_ROOTS="$rigWs/source" MDAT_SPAWN_SESSION_ID="$rigDeadId" MDAT_SPAWN_SANDBOX_ROOT="$rigBox" bash "$rigSession" --session-git-clone "$rigSrc" probe ) > "$rigTmp/out" 2> "$rigTmp/err" < /dev/null
rigRc=$?
rigAssert "--session-git-clone from that session: exit 0, and the clone is in its sandbox" "$rigRc:$( < "$rigTmp/out" )" "0:$rigBox/output/probe"
rigAssert "it commits as that member" "$( rigGit -C "$rigBox/output/probe" config --get user.name 2> /dev/null )" rig-b

echo "-- 3. an ordinary mint is as it was --"
rigLiveId="$( rigMint scratch-live "$$" rig-b )"
rigRecord="$rigWs/.local/agents/spawned/$rigLiveId/$rigLiveId.spawn.md"
rigAssert "its run record has the keys it always had" "$( rigKeys "$rigRecord" )" "session-id spawn-id start-context tracking-name host workspace owner status started-at description run-process "
rigAssert "naming its member and the server's process" "$( awk -F ': ' '$1 == "owner" { print $2 ; }' "$rigRecord" ):$( awk -F ': ' '$1 == "run-process" { split( $2, runWords, " " ) ; print runWords[1] ; }' "$rigRecord" )" "rig-b:$$"
rigAssert "and the helper resolves its member" "$( rigActing "$rigLiveId" )" rig-b

echo "-- 4. no session, no member --"
rigAssert "an id that was never minted resolves none" "$( rigActing rig-never-minted )" ""
rigAssert "a session folder that holds no member resolves none" "$( rigActing rig-plain )" ""

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ ROOT SESSION MEMBER CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'ROOT_SESSION_MEMBER: OK (%d assertions, offline)\n' "$rigPassCount"
