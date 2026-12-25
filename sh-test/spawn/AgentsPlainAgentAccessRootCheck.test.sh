#!/usr/bin/env bash
## Behavioural check on the roots and the clock of a plain agent (`--access-root`, `--max-seconds` of --spawn-plain-agent, and the bare branch of the console script), run, not read.
## Held: the roots named reach the console by MDAT_SPAWN_ACCESS_ROOTS, a directory a line, and none named leaves none whatever the caller’s environment holds; a root with no --tools workspace, and a directory that is none, are refused with nothing started;
## a run past --max-seconds is ended with what it started, fails, and says why, and one inside it is as before; the console script gives a leg a read and a write root for each root, a read root only for `:ro`, and refuses a client that cannot be limited.
## Offline: a stand-in console answers, no model is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigOrigin="$( cd "$MDLT_ORIGIN" && pwd -P )" || exit 1
rigPackage="$rigOrigin/myx/myx.distro-agents"
rigTool="$rigPackage/sh-scripts/DistroAgentsTools.fn.sh"
rigDispatcher="$rigPackage/sh-scripts/DistroAgentsDispatcher.fn.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigTool" ] && [ -f "$rigDispatcher" ] || rigRefuse "the tools are not at the origin this workspace resolves: $rigPackage"
. "$rigPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsPlainAgentAccessRootCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigWs="$rigTmp/ws"
rigCallerWs="$rigTmp/caller"
mkdir -p "$rigWs/.local/agents/sessions/rig-sess" "$rigWs/.local/temp" "$rigCallerWs/.local/agents/sessions/rig-caller-sess" "$rigTmp/home" "$rigTmp/skills" "$rigTmp/bin"
printf 'system\n' > "$rigCallerWs/.local/agents/sessions/rig-caller-sess/security.tier"
printf '#!/bin/sh\nexit 7\n' > "$rigTmp/bin/curl" ; chmod +x "$rigTmp/bin/curl"

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigEnv(){ ## command... -- run in the rig workspace
	( cd "$rigWs" && env -i HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" RIG_TMP="$rigTmp" "$@" )
}
rigSet(){ ## preset, key, value
	rigEnv bash "$rigTool" --agents-config-option "preset-$1" --upsert "$2" "$3" > /dev/null 2>&1 < /dev/null || rigRefuse "the preset $1 did not take $2=$3"
}
rigSet rig-plain PRESET_CLI_SERVICE standard-v1
rigSet rig-plain PRESET_ENDPOINT_URL https://rig-plain.invalid/v1
rigSet rig-plain PRESET_MODEL_OR_MACRO rig-model
rigSet rig-plain PRESET_CONTEXT_MAX_SIZE 200
rigStub(){ ## script text -- the stand-in console of the rig workspace
	printf '#!/bin/sh\n%s\n' "$1" > "$rigWs/DistroAgentsConsole.sh" ; chmod +x "$rigWs/DistroAgentsConsole.sh"
}
rigPlain(){ ## words... -- one plain agent call from the session of the rig, the dispatch `hello` on standard input; stdout in plain.out, stderr in plain.err
	printf 'hello\n' | rigEnv env MDAT_SPAWN_SESSION_ID=rig-caller-sess MDAT_CALLER_WORKSPACE="$rigCallerWs" bash "$rigDispatcher" --spawn-plain-agent --cli-preset rig-plain "$@" --from-stdin > "$rigTmp/plain.out" 2> "$rigTmp/plain.err"
	rigRc=$?
}
mkdir -p "$rigTmp/rootA" "$rigTmp/rootB"

echo "-- 1. the roots reach the console --"
rigStub 'cat > /dev/null ; printf "ROOTS=%s|SECONDS=%s\n" "$( printf %s "${MDAT_SPAWN_ACCESS_ROOTS:-}" | tr "\n" ";" )" "${MDAT_SPAWN_MAX_SECONDS:-}"'
rigPlain --tools workspace --access-root "$rigTmp/rootA" --access-root "$rigTmp/rootB:ro" --max-seconds 60
rigAssert "both roots, a line each, in the order given, and the seconds" "$rigRc $( cat "$rigTmp/plain.out" )" "0 ROOTS=$rigTmp/rootA;$rigTmp/rootB:ro|SECONDS=60"
printf 'hello\n' | rigEnv env MDAT_SPAWN_SESSION_ID=rig-caller-sess MDAT_CALLER_WORKSPACE="$rigCallerWs" MDAT_SPAWN_ACCESS_ROOTS=/junk MDAT_SPAWN_MAX_SECONDS=5 bash "$rigDispatcher" --spawn-plain-agent --cli-preset rig-plain --from-stdin > "$rigTmp/plain.out" 2> "$rigTmp/plain.err"
rigAssert "none named: none left, whatever the caller’s environment held" "$( cat "$rigTmp/plain.out" )" "ROOTS=|SECONDS="

echo "-- 2. refused, nothing started --"
rigStub 'echo STARTED > "'"$rigTmp"'/started"'
rigPlain --access-root "$rigTmp/rootA"
rigAssert "a root with no --tools workspace" "$rigRc $( grep -c 'needs --tools workspace' "$rigTmp/plain.err" ) $( [ -e "$rigTmp/started" ] && echo started || echo none )" "1 1 none"
rigPlain --tools workspace --access-root "$rigTmp/missing"
rigAssert "a directory that is none" "$rigRc $( grep -c 'no directory at' "$rigTmp/plain.err" ) $( [ -e "$rigTmp/started" ] && echo started || echo none )" "1 1 none"
rigPlain --tools workspace --max-seconds 0
rigAssert "no seconds" "$rigRc $( [ -e "$rigTmp/started" ] && echo started || echo none )" "1 none"

echo "-- 3. the clock --"
rigStub 'cat > /dev/null ; sleep 31 & wait'
rigBegan="$( date +%s )"
rigPlain --max-seconds 2
rigAssert "a run past its seconds is ended and fails, said" "$rigRc $( grep -c 'took more than --max-seconds (2) and was ended' "$rigTmp/plain.err" ) $(( $( date +%s ) - rigBegan < 15 ? 1 : 0 ))" "1 1 1"
sleep 1
rigAssert "what it started is gone" "$( ps -ax -o command= | grep -c '[s]leep 31' )" "0"
rigAssert "its record says failed with the code" "$( grep -l 'exit-code: 124' "$rigWs"/.local/agents/spawned/*/*.spawn.md 2> /dev/null | awk 'END { print NR ; }' )" "1"
rigStub 'cat > /dev/null ; echo done'
rigPlain --max-seconds 30
rigAssert "a run inside its seconds is as before" "$rigRc $( cat "$rigTmp/plain.out" )" "0 done"

echo "-- 4. the console script --"
rigTemplate="$rigPackage/sh-lib/manager/AgentsConsoleShellScript.template.sh"
{ printf 'DAGC_CLI=leg DAGC_ACCESS_FLAG=--access-read-root DAGC_ACCESS_WRITE_FLAG="${RIG_WRITE_FLAG-}" DAGC_ACCESS_ARGS=() MDAT_SPAWN_BARE=true\n'
  awk '/is a bare run: no member, so no roots of one are added/ { foundFlag = 1 ; print "if true ; then" ; } foundFlag { print ; } foundFlag && /^\tfi$/ { exit ; }' "$rigTemplate" ; printf 'fi\nprintf "%%s|" "${DAGC_ACCESS_ARGS[@]}" ; echo\n'
} > "$rigTmp/block.sh"
rigBlock(){ ## write flag, roots -- the bare branch with those, its output
	( RIG_WRITE_FLAG="$1" MDAT_SPAWN_ACCESS_ROOTS="$2" bash "$rigTmp/block.sh" 2>&1 ; echo "rc=$?" ) | tr '\n' ' '
}
rigAssert "the block was found in the template" "$( grep -c 'cannot be limited to roots' "$rigTmp/block.sh" )" "1"
rigAssert "a root read and write, one read only: three flags in order" "$( rigBlock --access-write-root $'/a\n/b:ro' )" "# console: leg is a bare run: no member, so no roots of one are added --access-read-root|/a|--access-write-root|/a|--access-read-root|/b| rc=0 "
rigAssert "no roots named: no flags, as before" "$( rigBlock --access-write-root '' )" "# console: leg is a bare run: no member, so no roots of one are added | rc=0 "
rigAssert "a client with no write flag cannot be limited: refused, not started on the wide set" "$( rigBlock '' '/a' | grep -c 'cannot be limited to roots' ) $( rigBlock '' '/a' | grep -c 'rc=1' )" "1 1"

printf '%s PASS, %s FAIL\n' "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" -eq 0 ]
