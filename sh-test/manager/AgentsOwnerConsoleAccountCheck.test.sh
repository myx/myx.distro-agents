#!/usr/bin/env bash
## Behavioural check that the console-to-owner mapping is declared where it is READ:
## HUMAN_OWNER_CONSOLE_ACCOUNT, whose absence made every owner action from the console
## escalate and fail ("no thread of its session is known"), must stand in the magic-team
## scope (a form row, not a raw key) and in the option catalogue, and the authority gate
## must still read that same name. Offline; reads the package only.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigHere="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigPassCount=0 rigFailCount=0
rigAssert(){ if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 )) ; else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 )) ; fi ; }
## A workspace of its own, with one preset: the team scope is drawn only where a preset stands.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsOwnerConsoleAccountCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
rigWs="$rigTmp/ws"
trap 'rm -rf -- "$rigTmp"' EXIT
mkdir -p "$rigWs/.local/.agents"
printf 'PRESET_CLI_SERVICE=claude\n' > "$rigWs/.local/.agents/preset-base.agent.env"
## Each call runs in a shell of its own: the scope include's chain ends its process when it
## dispatches, so a test that sourced it in place would end with it.
rigKnown(){ ## scope
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" "$BASH" -c '. "$1/settings/AgentsTools.Preset.decl.include" ; . "$1/manager/AgentsTools.ManagerScopeAgents.decl.include" ; AgentsToolsManagerScopeAgentsKnown "$2"' _ "$rigHere" "$1" 2> /dev/null
}
rigSpec(){ ## key
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" "$BASH" -c '. "$1/config/AgentsTools.OwnerSetupOptionSpec.decl.include" ; AgentsToolsOwnerSetupOptionSpec "$2"' _ "$rigHere" "$1" 2> /dev/null
}

echo "-- the team's form offers it, as a text setting --"
rigRowText="$( rigKnown magic-team | LC_ALL=C grep -e '^HUMAN_OWNER_CONSOLE_ACCOUNT' | cut -f1-3 )"
rigAssert "the magic-team scope carries the setting as a text row" "$rigRowText" "HUMAN_OWNER_CONSOLE_ACCOUNT	text	-"

echo "-- the option catalogue knows it, and says what unset means --"
rigSpecText="$( rigSpec HUMAN_OWNER_CONSOLE_ACCOUNT )"
rigAssert "it is a magic-team option" "${rigSpecText%%|*}" "magic-team"
case "$rigSpecText" in *"human-owner"*|*"human owner"*) rigMapped="yes" ;; *) rigMapped="no" ;; esac
rigAssert "its words name the human-owner it maps to" "$rigMapped" "yes"
case "$rigSpecText" in *"Unset"*) rigUnsetWords="yes" ;; *) rigUnsetWords="no" ;; esac
rigAssert "and what unset means" "$rigUnsetWords" "yes"

echo "-- the reader and the declaration name the same key --"
## The gate itself, called for real against the rig's own magic-team scope (the epic's bug: without the
## setting every owner action from the console escalated and failed).
: "${MDSC_INMODE:=extern}" "${MDLT_OPTION:=--run-from-path $MDLT_ORIGIN}" "${MDSC_OPTION:=--run-from-path $MDLT_ORIGIN}"
export MDSC_INMODE MDLT_OPTION MDSC_OPTION
rigNamed(){ ## member name -- the authority gate's own verdict, as rc
	MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" "$BASH" -c '. "$1/questions/AgentsTools.Authority.decl.include" ; AgentsToolsAuthorityOwnerNamed "$2"' _ "$rigHere" "$1" > /dev/null 2>&1 ; echo $?
}
printf '%s\n' 'HUMAN_OWNER_CONSOLE_ACCOUNT=myx' > "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "the gate takes the mapped console account as the owner" "$( rigNamed user-myx )" "0"
rigAssert "and no other console account" "$( rigNamed user-other )" "1"
rigAssert "and no member of the same name as the account" "$( rigNamed myx )" "1"
printf '%s\n' 'HUMAN_OWNER_CONSOLE_ACCOUNT=other' > "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "a changed mapping moves the owner with it (the gate reads the setting, not a built-in name)" "$( rigNamed user-myx ) $( rigNamed user-other )" "1 0"
: > "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "unset maps no one" "$( rigNamed user-myx )" "1"
rigAssert "and no member scope offers it" "$( rigKnown magic-tester | grep -c -e '^HUMAN_OWNER_CONSOLE_ACCOUNT' )" "0"

if [ "$rigFailCount" = 0 ] ; then printf 'OWNER_CONSOLE_ACCOUNT: OK (%s assertions, offline)\n' "$rigPassCount" ; exit 0 ; fi
printf '⛔ OWNER_CONSOLE_ACCOUNT CHECK FAILED: %s of %s assertion(s)\n' "$rigFailCount" "$(( rigPassCount + rigFailCount ))" ; exit 1
