#!/usr/bin/env bash
## Behavioural check on the common option set of the commands (F2.2 of the refactorings epic): --team-member, --session-id, --spawn-id, --select-workspace and
## --tooling-origin, and the operation that shows what they resolve, --intern-context-show, run rather than read, in a rig: two workspaces the machine knows, one it
## does not, a home with the registries, and the real tooling (AgentsTools.CommonOptions.decl.include and the entry of each tool). Every option and every default is
## tested through --intern-context-show. Held:
##   1. THE DEFAULTS at the console: team-member user-<account> (USER), session-id empty, spawn-id `shell-console`, the workspace and the origin as the call runs; the
##      five lines first, then every MDAT_* and MDLT_* variable by name, `<name>: <value>`.
##   2. IMPLIED from the environment, with a JOINED session first: the spawn id is the child's (MDAT_SPAWN_SESSION_ID) and the session id the native one (MDAT_SESSION_ID),
##      two facts; team-member from MDAT_SPAWN_AGENT.
##   3. THE OPTIONS override them at the console; a value is needed, once each, a run directly after the operation; a stray argument is refused.
##   4. NO ACCOUNT: nothing is given and the call is refused, never `user-` or `user-unknown`. The console may not become a member by --team-member (F6.10: it
##      answers as user-<account>): for an operation without a member positional only its own default is accepted; member-first operations keep the positional's meaning.
##   5. SECRETS are printed in the one form of a credential (F11.8), never whole; a value of several lines is one line.
##   6. THE MEMBER POSITIONAL: an operation that takes a member first gets the resolved one there (named, or implied), the old positional still works, two members
##      named are refused, and a member session naming another member is refused exactly as it is without the option; for an operation without a member positional the same.
##   7. A MEMBER SESSION restates its own ids and no other; a workspace only the one it is in or the one it is set up in; an origin only of a workspace the machine
##      knows (a tree it controls would bypass every gate). The console is unrestricted.
##   9. REQUIRED WHERE THE CONTEXT DOES NOT HOLD IT: an operation whose syntax writes a common option unbracketed needs its value from the option or its variable;
##      with neither the call is refused naming the option ("needs --session-id: no MDAT_SESSION_ID in this context"), never run with an empty value.
##   8. EVERY TOOL takes the options (the entry of each of the eight), and a call under --select-workspace reads that workspace.
##  10. THE HOIST of a --team-member after the operation's own words is one rule where it stands twice, in AgentsContext.FrontDoor.exec.include and in DistroAgentsContacts.fn.sh: the
##      words a forwarding operation (--client-operation-run) carries are never judged, and the two blocks are the same text.
## Offline, rig tree only.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] || rigRefuse "the tool is not at the origin this workspace resolves: $rigTool"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsCommonOptionsCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
## The effective account of these rigs is the USER they give: a stand-in `id` first on PATH says it (none where USER is empty), as the person at the console is the effective account
## (AgentsToolsConsoleAccount, sh-lib/member/AgentsTools.CallerCheck.decl.include).
mkdir -p "$rigTmp/idbin" && printf '#!/bin/sh\n[ "$*" = "-un" ] || exec /usr/bin/id "$@"\n[ -n "${USER:-}" ] || exit 1\necho "$USER"\n' > "$rigTmp/idbin/id" && chmod +x "$rigTmp/idbin/id"
rigFails=0 rigPasses=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPasses=$(( rigPasses + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFails=$(( rigFails + 1 ))
	fi
}
rigWs="$rigTmp/ws-a" rigWs2="$rigTmp/ws-b" rigWs3="$rigTmp/ws-c" rigHome="$rigTmp/home" rigData="$rigTmp/data" rigSkills="$rigTmp/skills" rigEvil="$rigTmp/evil"
mkdir -p "$rigWs/.local/temp" "$rigWs/.local/agents" "$rigWs2/.local/temp" "$rigWs2/.local/agents/spawned/sess-b" "$rigWs3/.local/temp" "$rigHome/.agents/magic-team" "$rigData" "$rigSkills/magic-rig" "$rigSkills/magic-team" "$rigEvil" "$rigWs2/source"
printf '# rig armed\n' > "$rigSkills/magic-rig/magic-rig.armed.md"
rigCopyTree "$MDLT_ORIGIN/myx" "$rigEvil/myx" ; rigCopyTree "$MDLT_ORIGIN/myx" "$rigWs2/source/myx"
printf -- '---\nsession-id: sess-b\nspawn-id: run-b\nstart-context: spawned\nworkspace: ws-b\nowner: magic-rig\nstatus: spawn-started\nstarted-at: 2026-10-20 10:00 +0300\n---\n\n# Spawn session: run-b\n' > "$rigWs2/.local/agents/spawned/sess-b/run-b.spawn.md"
## The machine: ws-a (here) and ws-b are workspaces it knows (a place of ws-a's registry names ws-b); ws-c it does not. magic-rig is set up here, keeper-other only in ws-b.
printf 'ws-b-place\tworkspace\tread-write\t%s\tworkspace\n' "$rigWs2" > "$rigWs/.local/agents/directories.registry"
printf 'magic-rig\t%s\tsource-link\tmyx/pkg/skillset/magic-rig\t%s\nkeeper-other\t%s\tsource-link\tmyx/pkg/skillset/keeper-other\t%s\n' "$rigWs" "$rigTmp/x1" "$rigWs2" "$rigTmp/x2" > "$rigHome/.agents/magic-team/members.registry"
rigRc=0
rigRun(){ ## result prefix, VAR=value..., --, words... -- one call of the tool; rc in rigRc
	local runOut="$1" runEnv=() ; shift
	while [ "$1" != -- ] ; do runEnv+=( "$1" ) ; shift ; done ; shift
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" USER=rigacct PATH="$rigTmp/idbin:$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" RIG_TMP="$rigTmp" ${runEnv[@]+"${runEnv[@]}"} \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; exec bash "$@"' rig "$rigTool" "$@" ) > "$runOut.out" 2> "$runOut.err" < /dev/null
	rigRc=$?
}
rigLine(){ ## name, file -- the value of the line `name: value`, as printed ("<none>" where there is no such line)
	LC_ALL=C awk -v wantText="$1: " 'index( $0, wantText ) == 1 { print substr( $0, length( wantText ) + 1 ) ; foundFlag = 1 ; exit ; } index( $0, substr( wantText, 1, length( wantText ) - 1 ) ) == 1 && length( $0 ) == length( wantText ) - 1 { print "" ; foundFlag = 1 ; exit ; } END { if ( ! foundFlag ) print "<none>" ; }' "$2"
}
rigHas(){ ## fixed text, file -- how many lines of the file hold it
	grep -c -F -- "$1" "$2" || :
}
rigSame(){ ## file, file -- `same`, or the first of what differs
	if cmp -s "$1" "$2" ; then printf same ; else printf 'DIFF:' ; diff "$1" "$2" | head -c 160 | LC_ALL=C tr '\n' '~' ; fi
}
rigBegin=$( date +%s )

echo "-- 1. the defaults at the console --"
rigRun "$rigTmp/a1" -- --intern-context-show
rigAssert "the five lines first: user-<account>, no session, shell-console, the workspace, the origin" "$rigRc $( head -n 5 "$rigTmp/a1.out" | LC_ALL=C tr '\n' '|' )" "0 team-member: user-rigacct|session-id: |spawn-id: shell-console|select-workspace: $rigWs|tooling-origin: $MDLT_ORIGIN|"
rigAssert "then the MDAT_* and MDLT_* variables, each as name: value, by name" "$( tail -n +6 "$rigTmp/a1.out" | LC_ALL=C grep -c -v -E '^(MDAT|MDLT)_[A-Z0-9_]*: ' || : ) $( tail -n +6 "$rigTmp/a1.out" | LC_ALL=C cut -d: -f1 | LC_ALL=C sort -c 2>&1 | wc -l | tr -d ' ' ) $( rigLine MDAT_DATA_ROOT "$rigTmp/a1.out" ) $( rigLine MDLT_ORIGIN "$rigTmp/a1.out" )" "0 0 $rigData $MDLT_ORIGIN"

echo "-- 2. implied from the environment: a joined session --"
rigRun "$rigTmp/b1" MDAT_SPAWN_AGENT=magic-rig MDAT_SESSION_ID=native-1 MDAT_SPAWN_SESSION_ID=child-9 -- --intern-context-show
rigAssert "the spawn id is the child's and the session id the native one, two facts; the member is the session's" "$rigRc $( rigLine team-member "$rigTmp/b1.out" ) $( rigLine session-id "$rigTmp/b1.out" ) $( rigLine spawn-id "$rigTmp/b1.out" )" "0 magic-rig native-1 child-9"

echo "-- 3. the options override them at the console --"
rigRun "$rigTmp/c1" -- --intern-context-show --team-member user-rigacct --session-id s-7 --spawn-id c-8
rigAssert "team-member, session-id and spawn-id" "$rigRc $( rigLine team-member "$rigTmp/c1.out" ) $( rigLine session-id "$rigTmp/c1.out" ) $( rigLine spawn-id "$rigTmp/c1.out" )" "0 user-rigacct s-7 c-8"
rigRun "$rigTmp/c2" -- --intern-context-show --select-workspace "$rigWs2"
rigRun "$rigTmp/c3" -- --intern-context-show --select-workspace ws-b-place
rigAssert "a workspace by absolute path and by place name, the call made there" "$( rigLine select-workspace "$rigTmp/c2.out" ) $( rigLine select-workspace "$rigTmp/c3.out" ) $( rigLine MMDAPP "$rigTmp/c2.out" )" "$rigWs2 $rigWs2 <none>"
rigRun "$rigTmp/c4" -- --intern-context-show --select-workspace "$rigWs2" --tooling-origin source
rigRun "$rigTmp/c5" -- --intern-context-show --tooling-origin "$rigEvil"
rigAssert "an origin by spec (source of the workspace selected) and by absolute path, the call made from it" "$( rigLine tooling-origin "$rigTmp/c4.out" ) $( rigLine select-workspace "$rigTmp/c4.out" ) $( rigLine tooling-origin "$rigTmp/c5.out" ) $( rigLine MDLT_ORIGIN "$rigTmp/c5.out" )" "$rigWs2/source $rigWs2 $rigEvil $rigEvil"
rigRun "$rigTmp/c6" -- --intern-context-show --team-member user-rigacct
rigAssert "an option alone leaves the others implied" "$( rigLine team-member "$rigTmp/c6.out" ) $( rigLine session-id "$rigTmp/c6.out" ) $( rigLine spawn-id "$rigTmp/c6.out" ) $( rigLine select-workspace "$rigTmp/c6.out" )" "user-rigacct  shell-console $rigWs"
rigRun "$rigTmp/c7" MDAT_SPAWN_SESSION_ID=child-9 -- --intern-context-show --spawn-id shell-console
rigAssert "--spawn-id shell-console is the shell CLI: no spawned session" "$( rigLine spawn-id "$rigTmp/c7.out" ) $( rigLine MDAT_SPAWN_SESSION_ID "$rigTmp/c7.out" )" "shell-console <none>"

echo "-- 4. refused: a value, once, a run after the operation, a stray argument --"
rigRun "$rigTmp/d1" -- --intern-context-show --session-id
rigRun "$rigTmp/d2" -- --intern-context-show --team-member user-rigacct --team-member user-other
rigRun "$rigTmp/d3" -- --intern-context-show --session-id 'bad id'
rigRun "$rigTmp/d4" -- --intern-context-show stray
rigRun "$rigTmp/d5" -- --intern-context-show --select-workspace "$rigTmp/nowhere"
rigRun "$rigTmp/d6" -- --intern-context-show --select-workspace not-a-place
rigRun "$rigTmp/d7" -- --intern-context-show --tooling-origin "$rigTmp/home"
rigRun "$rigTmp/d8" -- --intern-context-show --tooling-origin somewhere
rigRun "$rigTmp/d9" -- --intern-context-show --team-member 'bad/name'
rigAssert "a missing value, a repeated option with another value, a bad id, a stray argument, a missing and an unknown workspace, an origin without the tooling and one that is no spec, a bad member: each refused, rc 1, nothing printed" "$( for rigN in d1 d2 d3 d4 d5 d6 d7 d8 d9 ; do printf '%s' "$( [ ! -s "$rigTmp/$rigN.out" ] && [ -s "$rigTmp/$rigN.err" ] && printf y || printf n )" ; done ) $( rigHas 'takes a value' "$rigTmp/d1.err" ) $( rigHas 'is given twice' "$rigTmp/d2.err" ) $( rigHas 'takes only the common options' "$rigTmp/d4.err" ) $( rigHas 'is no place this machine knows' "$rigTmp/d6.err" ) $( rigHas 'holds no myx.distro-agents tooling' "$rigTmp/d7.err" )" "yyyyyyyyy 1 1 1 1 1"
rigRun "$rigTmp/d11" -- --intern-context-show --tooling-origin .local
rigRun "$rigTmp/d12" -- --member-help ''
rigAssert "the spec .local of a workspace that holds no tooling is refused; the old positional is retired (S21.3), so an empty first argument also gets the implied member ahead of it, one argument too many" "$( rigHas 'holds no myx.distro-agents tooling' "$rigTmp/d11.err" ) $( rigHas 'takes exactly one argument' "$rigTmp/d12.err" )" "1 1"
rigRun "$rigTmp/d10" -- --intern-context-show --team-member user-rigacct --session-id s-1 stray --spawn-id late
rigAssert "an option after the operation's own argument is not an option: the stray argument is what is refused" "$( rigHas 'takes only the common options, got: stray' "$rigTmp/d10.err" )" "1"

echo "-- 5. no account --"
rigRun "$rigTmp/e1" USER= -- --intern-context-show
rigRcE1=$rigRc
rigRun "$rigTmp/e2" USER= -- --member-help
rigRun "$rigTmp/e3" USER= -- --member-help --team-member magic-rig
rigRun "$rigTmp/e4" USER= -- --intern-context-show --team-member keeper-x
rigRun "$rigTmp/e5" -- --intern-context-show --team-member magic-coordinator
rigRun "$rigTmp/e6" -- --upsert-inbox-note --team-member magic-coordinator note-x.md
rigAssert "no account, no member's session: the call is refused, no user- is given" "$rigRcE1 $( [ ! -s "$rigTmp/e1.out" ] && printf none ) $( rigHas 'needs --team-member: no MDAT_SPAWN_AGENT in this context and no account (USER)' "$rigTmp/e1.err" ) $( rigHas 'user-' "$rigTmp/e1.out" )" "1 none 1 0"
rigAssert "the same for an operation that takes a member first" "$( [ ! -s "$rigTmp/e2.out" ] && printf none ) $( rigHas 'needs --team-member: no MDAT_SPAWN_AGENT in this context and no account (USER)' "$rigTmp/e2.err" )" "none 1"
rigAssert "an operation that takes a member first keeps today's positional meaning with the option, account or none" "$( rigHas '# Duty instructions' "$rigTmp/e3.err" )" "1"
rigAssert "the console may not become a member by --team-member (F6.10): with no account, or with one, naming another is refused with the line, and nothing is printed" "$( [ ! -s "$rigTmp/e4.out" ] && printf none ) $( rigHas 'this is the console, which answers as user-<account> and never as another member, and --team-member names keeper-x' "$rigTmp/e4.err" ) $( [ ! -s "$rigTmp/e5.out" ] && printf none ) $( rigHas 'which answers as user-rigacct and never as another member, and --team-member names magic-coordinator' "$rigTmp/e5.err" )" "none 1 none 1"
rigAssert "a member-first operation from the console naming magic-coordinator is no wider than the positional: the op's own check, not this line" "$( rigHas 'which answers as' "$rigTmp/e6.err" )" "0"

echo "-- 6. secrets --"
rigRun "$rigTmp/f1" MDAT_RIG_API_TOKEN=abcdefghijklmnop MDAT_RIG_PASSWORD=pw MDAT_RIG_SECRET_KEY=0123456789abcdefghijklmnopqrstuvwxyz0123456789ABCDEFGHIJKLMNOP0123456789abcdefghijklmnopqrstuvwxyz MDLT_RIG_CREDENTIAL=abcdefgh MDAT_RIG_PLAIN=visible "MDAT_RIG_MULTI=a
b" -- --intern-context-show
rigAssert "a token: its first quarter (not under 4) and a * for the rest; a password under 4: all *; a long key: 20 characters at most" "$( rigLine MDAT_RIG_API_TOKEN "$rigTmp/f1.out" ) $( rigLine MDAT_RIG_PASSWORD "$rigTmp/f1.out" ) $( rigLine MDAT_RIG_SECRET_KEY "$rigTmp/f1.out" | LC_ALL=C cut -c1-24 ) $( rigLine MDLT_RIG_CREDENTIAL "$rigTmp/f1.out" )" "abcd************ ** 0123456789abcdefghij**** abcd****"
rigAssert "no secret is whole anywhere in the output; a plain value is; several lines are one" "$( rigHas abcdefghijklmnop "$rigTmp/f1.out" ) $( rigHas '0123456789abcdefghijklmnopqrstuvwxyz' "$rigTmp/f1.out" ) $( rigLine MDAT_RIG_PLAIN "$rigTmp/f1.out" ) $( rigLine MDAT_RIG_MULTI "$rigTmp/f1.out" )" '0 0 visible a\nb'

echo "-- 7. the member positional --"
rigRun "$rigTmp/g1" -- --member-help magic-rig
rigRun "$rigTmp/g2" -- --member-help --team-member magic-rig
rigRun "$rigTmp/g3" MDAT_SPAWN_AGENT=magic-rig -- --member-help
rigAssert "the option and the implied member give the same help (it is written on stderr); the old positional is retired (S21.3), so a real first argument there is one argument too many" "$( rigSame "$rigTmp/g2.err" "$rigTmp/g3.err" ) $( rigHas '# Duty instructions' "$rigTmp/g2.err" ) $( rigHas 'takes exactly one argument' "$rigTmp/g1.err" )" "same 1 1"
rigRun "$rigTmp/g5" -- --member-help --team-member keeper-third magic-rig
rigAssert "the option fills the place of the positional: a second member after it is the operation's own argument, which this one refuses" "$( [ ! -s "$rigTmp/g5.out" ] && printf none ) $( rigHas 'takes exactly one argument' "$rigTmp/g5.err" )" "none 1"
rigRun "$rigTmp/g6" -- --member-help
rigAssert "at the console the implied member is user-<account>, the operation then says that member is none" "$( rigHas 'user-rigacct' "$rigTmp/g6.err" )" "1"
rigRun "$rigTmp/h1" MDAT_SPAWN_AGENT=magic-rig -- --upsert-inbox-note keeper-third note-x.md
rigRun "$rigTmp/h2" MDAT_SPAWN_AGENT=magic-rig -- --upsert-inbox-note --team-member keeper-third note-x.md
rigAssert "the option still refuses a member session naming another member; the old positional is retired (S21.3), so its first word is the implied member's own operation argument, the item name, which that operation refuses" "$( rigHas 'this session acts as magic-rig, so it cannot act as keeper-third' "$rigTmp/h2.err" ) $( rigHas 'must end in .md -- every inbox item is a markdown document: keeper-third' "$rigTmp/h1.err" )" "1 1"
rigRun "$rigTmp/h3" MDAT_SPAWN_AGENT=magic-rig -- --intern-context-show --team-member keeper-third
rigRun "$rigTmp/h4" MDAT_SPAWN_AGENT=magic-rig -- --intern-context-show --team-member magic-rig
rigAssert "an operation without a member positional: another member is refused, itself is restated" "$( rigHas 'this session acts as magic-rig, so it cannot act as keeper-third' "$rigTmp/h3.err" ) $( [ ! -s "$rigTmp/h3.out" ] && printf none ) $( rigLine team-member "$rigTmp/h4.out" )" "1 none magic-rig"

rigRun "$rigTmp/h5" MDAT_SPAWN_AGENT=magic-rig -- --settle-pending-reply --team-member magic-rig no-such-ask --reason "a --team-member word in the reason" --withdraw
rigAssert "an option word inside a value is the value: the operation gets its member and its id, and refuses only the record it cannot find" "$( rigHas 'no pending-reply record no-such-ask' "$rigTmp/h5.err" ) $( rigHas 'invalid option' "$rigTmp/h5.err" )" "1 0"

echo "-- 8. a member session: ids, workspace, origin --"
rigRun "$rigTmp/i1" MDAT_SPAWN_AGENT=magic-rig MDAT_SESSION_ID=native-1 MDAT_SPAWN_SESSION_ID=child-9 -- --intern-context-show --session-id native-2
rigRun "$rigTmp/i2" MDAT_SPAWN_AGENT=magic-rig MDAT_SESSION_ID=native-1 MDAT_SPAWN_SESSION_ID=child-9 -- --intern-context-show --spawn-id child-8
rigRun "$rigTmp/i3" MDAT_SPAWN_AGENT=magic-rig MDAT_SESSION_ID=native-1 MDAT_SPAWN_SESSION_ID=child-9 -- --intern-context-show --session-id native-1 --spawn-id child-9
rigAssert "another session's id or spawn id is refused; its own is restated" "$( rigHas 'not its own (native-1)' "$rigTmp/i1.err" ) $( rigHas 'not its own (child-9)' "$rigTmp/i2.err" ) $( rigLine session-id "$rigTmp/i3.out" ) $( rigLine spawn-id "$rigTmp/i3.out" )" "1 1 native-1 child-9"
rigRun "$rigTmp/j1" MDAT_SPAWN_AGENT=magic-rig -- --intern-context-show --select-workspace "$rigWs3"
rigRun "$rigTmp/j2" MDAT_SPAWN_AGENT=magic-rig -- --intern-context-show --select-workspace "$rigWs2"
rigRun "$rigTmp/j3" MDAT_SPAWN_AGENT=magic-rig -- --intern-context-show --select-workspace "$rigWs"
rigRun "$rigTmp/j4" MDAT_SPAWN_AGENT=keeper-other -- --intern-context-show --select-workspace "$rigWs2"
rigAssert "a workspace the machine does not know: refused" "$( rigHas 'which this machine does not know as a workspace' "$rigTmp/j1.err" ) $( [ ! -s "$rigTmp/j1.out" ] && printf none )" "1 none"
rigAssert "a known workspace the member is not set up in: refused; the one it is in: accepted" "$( rigHas 'which is not the workspace it is in nor the one it is set up in' "$rigTmp/j2.err" ) $( [ ! -s "$rigTmp/j2.out" ] && printf none ) $( rigLine select-workspace "$rigTmp/j3.out" )" "1 none $rigWs"
rigAssert "the workspace the member-workspace resolution gives a member set up elsewhere: accepted" "$rigRc $( rigLine select-workspace "$rigTmp/j4.out" )" "0 $rigWs2"
rigRun "$rigTmp/k1" MDAT_SPAWN_AGENT=magic-rig -- --intern-context-show --tooling-origin "$rigEvil"
rigRun "$rigTmp/k2" MDAT_SPAWN_AGENT=magic-rig -- --intern-context-show --tooling-origin "$rigWs2/source"
rigRun "$rigTmp/k3" MDAT_SPAWN_AGENT=magic-rig -- --intern-context-show --tooling-origin "$MDLT_ORIGIN"
rigRun "$rigTmp/k4" MDAT_SPAWN_AGENT=magic-rig -- --intern-context-show --tooling-origin "$rigWs3/source"
mkdir -p "$rigWs3/source" ; rigCopyTree "$MDLT_ORIGIN/myx" "$rigWs3/source/myx"
rigRun "$rigTmp/k5" MDAT_SPAWN_AGENT=magic-rig -- --intern-context-show --tooling-origin "$rigWs3/source"
rigAssert "an arbitrary path (a tree with the tooling the member controls) is refused, and so is the source of a workspace the machine does not know" "$( rigHas 'not the origin of a workspace this machine knows' "$rigTmp/k1.err" ) $( [ ! -s "$rigTmp/k1.out" ] && printf none ) $( rigHas 'not the origin of a workspace this machine knows' "$rigTmp/k5.err" ) $( [ ! -s "$rigTmp/k5.out" ] && printf none )" "1 none 1 none"
rigAssert "the origin of a known workspace is accepted, and so is the one the session runs from" "$( rigLine tooling-origin "$rigTmp/k2.out" ) $( rigLine tooling-origin "$rigTmp/k3.out" )" "$rigWs2/source $MDLT_ORIGIN"

echo "-- 9. every tool takes the options --"
for rigT in DistroAgentsTools DistroAgentsDispatcher DistroAgentsSession DistroAgentsContacts DistroAgentsTesting AgentLibrarianTools AgentTestingTools AgentDispatcherTools ; do
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" USER=rigacct PATH="$rigTmp/idbin:$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
		bash "$rigPackage/sh-scripts/$rigT.fn.sh" --no-such-operation --session-id s-1 ) > "$rigTmp/t-$rigT.out" 2> "$rigTmp/t-$rigT.err" < /dev/null
	printf '%s ' "$rigT:$( rigHas '--session-id' "$rigTmp/t-$rigT.err" ):$( rigHas 'no-such-operation' "$rigTmp/t-$rigT.err" )" >> "$rigTmp/t-all"
done
rigAssert "each of the eight consumes the options and then meets the operation: its error names the operation (1) and never the option (0)" "$( cat "$rigTmp/t-all" )" "DistroAgentsTools:0:1 DistroAgentsDispatcher:0:1 DistroAgentsSession:0:1 DistroAgentsContacts:0:1 DistroAgentsTesting:0:1 AgentLibrarianTools:0:1 AgentTestingTools:0:1 AgentDispatcherTools:0:1 "
( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" USER=rigacct PATH="$rigTmp/idbin:$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
	bash "$rigPackage/sh-scripts/DistroAgentsDispatcher.fn.sh" --all-sessions --select-workspace "$rigWs2" ) > "$rigTmp/n1.out" 2> "$rigTmp/n1.err" < /dev/null
( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" USER=rigacct PATH="$rigTmp/idbin:$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" \
	bash "$rigPackage/sh-scripts/DistroAgentsDispatcher.fn.sh" --all-sessions ) > "$rigTmp/n2.out" 2> "$rigTmp/n2.err" < /dev/null
rigAssert "a call under --select-workspace reads that workspace (its run), the call without reads this one (none)" "$( rigHas 'run-b' "$rigTmp/n1.out" ) $( rigHas 'run-b' "$rigTmp/n2.out" )" "1 0"

echo "-- 10. required where the context does not hold it --"
## A rig origin whose manual holds one more operation, written with --session-id unbracketed (so it needs the value); everything else is the real package, linked.
rigOrg="$rigTmp/origin-needs" rigPkg="$rigOrg/myx/myx.distro-agents"
mkdir -p "$rigPkg/sh-lib/help"
for rigE in "$MDLT_ORIGIN"/myx/* ; do [ "${rigE##*/}" = myx.distro-agents ] || rigCopyTree "$rigE" "$rigOrg/myx/${rigE##*/}" ; done
for rigE in "$rigPackage"/* "$rigPackage"/.[a-zA-Z]* ; do [ -e "$rigE" ] || continue ; [ "${rigE##*/}" = sh-lib ] || rigCopyTree "$rigE" "$rigPkg/${rigE##*/}" ; done
for rigE in "$rigPackage"/sh-lib/* ; do [ "${rigE##*/}" = help ] || rigCopyTree "$rigE" "$rigPkg/sh-lib/${rigE##*/}" ; done
for rigE in "$rigPackage"/sh-lib/help/* ; do [ "${rigE##*/}" = Help.DistroAgentsTools.help.md ] || rigCopyTree "$rigE" "$rigPkg/sh-lib/help/${rigE##*/}" ; done
cp "$rigPackage/sh-lib/help/Help.DistroAgentsTools.help.md" "$rigPkg/sh-lib/help/Help.DistroAgentsTools.help.md"
printf '📘 syntax: DistroAgentsTools.fn.sh --librarian-rig-needs-session --session-id <session-id> <thing>\n' >> "$rigPkg/sh-lib/help/Help.DistroAgentsTools.help.md"
rigRunNeeds(){ ## result prefix, VAR=value..., --, words...
	local runOut="$1" runEnv=() ; shift
	while [ "$1" != -- ] ; do runEnv+=( "$1" ) ; shift ; done ; shift
	( cd "$rigWs" && env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigHome" USER=rigacct PATH="$rigTmp/idbin:$PATH" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrg" MDLT_OPTION="--run-from-path $rigOrg" MDAT_DATA_ROOT="$rigData" MDAT_SKILLSET_ROOT="$rigSkills" RIG_TMP="$rigTmp" ${runEnv[@]+"${runEnv[@]}"} \
		bash -c 'case "$MMDAPP" in "$RIG_TMP"/*) ;; *) exit 99 ;; esac ; exec bash "$@"' rig "$rigPkg/sh-scripts/DistroAgentsTools.fn.sh" "$@" ) > "$runOut.out" 2> "$runOut.err" < /dev/null
	rigRc=$?
}
rigRunNeeds "$rigTmp/p1" -- --librarian-rig-needs-session
rigRunNeeds "$rigTmp/p2" MDAT_SESSION_ID=native-1 -- --librarian-rig-needs-session
rigRunNeeds "$rigTmp/p3" -- --librarian-rig-needs-session --session-id native-2
rigRunNeeds "$rigTmp/p4" -- --librarian-rig-needs-session --session-id
rigAssert "neither the variable nor the option: refused naming the option, and the operation does not run" "$( rigHas 'needs --session-id: no MDAT_SESSION_ID in this context' "$rigTmp/p1.err" ) $( rigHas 'invalid option: --librarian-rig-needs-session' "$rigTmp/p1.err" ) $( [ ! -s "$rigTmp/p1.out" ] && printf none )" "1 0 none"
rigAssert "the variable alone, and the option alone, are enough: the call goes on to the dispatcher" "$( rigHas 'needs --session-id' "$rigTmp/p2.err" ) $( rigHas 'invalid option: --librarian-rig-needs-session' "$rigTmp/p2.err" ) $( rigHas 'needs --session-id' "$rigTmp/p3.err" ) $( rigHas 'invalid option: --librarian-rig-needs-session' "$rigTmp/p3.err" )" "0 1 0 1"
rigAssert "an option without a value is no value" "$( rigHas 'takes a value' "$rigTmp/p4.err" ) $( rigHas 'invalid option: --librarian-rig-needs-session' "$rigTmp/p4.err" )" "1 0"
rigAssert "control: the same operation under the real manual does not need it, and the implied context-show runs with no session at all" "$( rigLine session-id "$rigTmp/a1.out" | awk '{ print ( $0 == "" ? "empty" : $0 ) ; }' ) $( rigHas 'needs --session-id' "$rigTmp/a1.err" )" "empty 0"

echo "-- 11. the kept index of the manual --"
rigAssert "a fresh workspace keeps the index at its first call: one shell function, which every later call parses once" "$( LC_ALL=C sed -n 1p "$rigWs/.local/agents/common-options/index" 2> /dev/null ) $( grep -c '^AgentsCommonSyntaxRow(){' "$rigWs/.local/agents/common-options/index" 2> /dev/null || : )" "# format: myx.distro common-syntax 2 1"

echo "-- 12. the kept index follows its manual, whatever the manual's own time --"
## A rig origin of the reader and its builder alone, and a manual of one line, so the manual can be put back with an older time.
rigIdxOrg="$rigTmp/origin-index" rigIdxWs="$rigTmp/ws-index"
mkdir -p "$rigIdxOrg/myx/myx.distro-agents/sh-lib/help" "$rigIdxOrg/myx/myx.distro-agents/sh-lib/common" "$rigIdxWs/.local/agents" || exit 1
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsCommonSyntax.decl.include" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsCommonSyntaxIndex.awk" "$rigIdxOrg/myx/myx.distro-agents/sh-lib/common/" || exit 1
rigIdxManual="$rigIdxOrg/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsTools.help.md"
rigIdxFirst(){ ## -- whether the rig manual's one operation takes a member first, as a call of its own reads it
	( cd "$rigIdxWs" && env -i PATH="$PATH" MMDAPP="$rigIdxWs" MDLT_ORIGIN="$rigIdxOrg" bash -c '. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsCommonSyntax.decl.include" && AgentsCommonSyntax DistroAgentsTools.fn.sh --rig-index-op && printf "%s\n" "$agentsCommonFirst"' )
}
printf '📘 syntax: DistroAgentsTools.fn.sh --rig-index-op [--team-member <team-member>] <thing>\n' > "$rigIdxManual"
rigIdxThen="$( rigIdxFirst )"
printf '📘 syntax: DistroAgentsTools.fn.sh --rig-index-op <thing>\n' > "$rigIdxManual"
touch -t 202601010000 "$rigIdxManual"
rigIdxNow="$( rigIdxFirst )"
rigAssert "a manual put back with an older time than the index is a changed manual: the operation that took a member first then takes none" "$rigIdxThen $rigIdxNow" "yes no"

echo "-- 13. a --team-member after the operation's own words is judged as one given first --"
rigRun "$rigTmp/n1" MDAT_SPAWN_AGENT=magic-rig -- --settle-pending-reply --team-member magic-rig no-such-ask --team-member keeper-third --reason "a repeat" --withdraw
rigRun "$rigTmp/n2" MDAT_SPAWN_AGENT=magic-rig -- --settle-pending-reply --team-member magic-rig no-such-ask --team-member magic-rig --reason "a repeat" --withdraw
rigAssert "two different members, one of them later, are refused as given twice; the same member twice is one value and the operation runs on" "$( rigHas 'is given twice' "$rigTmp/n1.err" ) $( rigHas 'no pending-reply record' "$rigTmp/n1.err" ) $( rigHas 'is given twice' "$rigTmp/n2.err" ) $( rigHas 'no pending-reply record no-such-ask' "$rigTmp/n2.err" )" "1 0 0 1"

echo "-- 14. the hoist of --team-member is one rule in both places it stands, forwarded words excepted --"
## The hoist stands in AgentsContext.FrontDoor.exec.include and DistroAgentsContacts.fn.sh; --client-operation-run keeps its forwarded --team-member words unjudged.
rigToolMain="$rigTool"
rigTool="$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh"
rigRun "$rigTmp/o1" MDAT_SPAWN_AGENT=magic-rig -- --contact-record --team-member magic-rig no-such-id --team-member keeper-third
rigRun "$rigTmp/o2" MDAT_SPAWN_AGENT=magic-rig -- --client-operation-run magic-coordinator --client-comms-jira-board-list client-sou --team-member magic-rig --team-member keeper-third
rigTool="$rigPackage/sh-scripts/AgentDispatcherTools.fn.sh"
rigRun "$rigTmp/o3" MDAT_SPAWN_AGENT=magic-rig -- --client-operation-run magic-coordinator --client-comms-jira-board-list client-sou --team-member magic-rig --team-member keeper-third
rigTool="$rigToolMain"
rigAssert "control: an operation of DistroAgentsContacts.fn.sh judges a --team-member given after its words as one given first: two different members are refused" "$( rigHas 'is given twice' "$rigTmp/o1.err" )" "1"
rigAssert "the forwarding operation under DistroAgentsContacts.fn.sh is no operation of it: its forwarded --team-member words are not judged, and the call meets the operation" "$( rigHas 'is given twice' "$rigTmp/o2.err" ) $( rigHas 'invalid option: --client-operation-run' "$rigTmp/o2.err" )" "0 1"
rigAssert "control: the dispatcher's FrontDoor does not judge the same forwarded words either" "$( rigHas 'is given twice' "$rigTmp/o3.err" )" "0"
rigDoor="$( grep -l 'THE TEAM MEMBER OPTION STANDS ANYWHERE' "$rigPackage"/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigDoor" ] || rigRefuse "no one include of the package holds the hoist of --team-member: ${rigDoor:-none}"
## Each hoist runs from its first comment line to the end of its case, read without its indentation.
rigAssert "the hoist in DistroAgentsContacts.fn.sh is the hoist of AgentsContext.FrontDoor.exec.include, line for line" "$( awk '
	FNR == 1 { fileIndex++ ; blockOn = 0 ; linesLeft = 0 ; }
	/THE TEAM MEMBER OPTION STANDS ANYWHERE/ { blockOn = 1 ; }
	blockOn {
		sub( /^[ \t]+/, "" ) ; hoistBlock[fileIndex] = hoistBlock[fileIndex] $0 "\n"
		if ( $0 ~ /^set -- "\$hoistOperation"/ ) linesLeft = 3
		if ( linesLeft > 0 && --linesLeft == 0 ) nextfile
	}
	END {
		blockFound = ( hoistBlock[1] != "" ? "found" : "" )
		if ( hoistBlock[1] == hoistBlock[2] ) { printf "%s same", blockFound ; exit ; }
		doorCount = split( hoistBlock[1], doorLines, "\n" ) ; split( hoistBlock[2], contactLines, "\n" ) ; lineIndex = 1
		while ( lineIndex <= doorCount && doorLines[lineIndex] == contactLines[lineIndex] ) lineIndex++
		printf "%s DIFF:line %d: %s ~ %s", blockFound, lineIndex, doorLines[lineIndex], contactLines[lineIndex]
	}' "$rigDoor" "$rigPackage/sh-scripts/DistroAgentsContacts.fn.sh" )" "found same"

if [ "$rigFails" -ne 0 ] ; then
	echo "⛔ COMMON OPTIONS CHECK FAILED: $rigFails of $(( rigPasses + rigFails )) assertion(s)" >&2 ; exit 1
fi
printf 'COMMON_OPTIONS: OK (%d assertions, offline, rig tree only, %d seconds)\n' "$rigPasses" "$(( $( date +%s ) - rigBegin ))"
