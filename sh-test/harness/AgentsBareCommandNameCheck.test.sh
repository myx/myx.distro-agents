#!/usr/bin/env bash
## AgentsBareCommandNameCheck -- a family command runs by its bare name, in a shell whose context is set up (epic S12.26,
## task-20261109T1435Z-bare-command-names-run). Three names of three different family folders, each run as a bare word in a
## clean shell that sources the command path include, print their own help.
## Guards: the three bare names print help; the same three by `.fn.sh` print it too, so a bare failure is the name alone.
## Red: a bare name that resolves nowhere exits 127 and prints nothing.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigOrigin="${MDLT_ORIGIN:-$MMDAPP/.local}"
rigInclude="$rigOrigin/myx/myx.distro-.local/sh-lib/console-.local-path.include"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the path include is not at the origin this workspace resolves: $rigInclude"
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
rigHelp(){ ## bare|suffixed, command name -- yes where the shell prints a help line, no where it prints none
	env -i PATH="$rigPath" MDLT_ORIGIN="$rigOrigin" MMDAPP="$MMDAPP" bash -c '
		. "$1" > /dev/null 2>&1 || :
		rigCallName="$3"
		[ "$2" = bare ] || rigCallName="$3.fn.sh"
		case "$( "$rigCallName" --help 2>&1 )" in
			*"syntax:"*) printf yes ;;
			*) printf no ;;
		esac' _ "$rigInclude" "$1" "$2"
}

echo "-- 1. a command runs by its bare name --"
rigAssert "the deploy command runs by its bare name"  "$( rigHelp bare DeployProjectSsh )" yes
rigAssert "the agents command runs by its bare name"  "$( rigHelp bare DistroAgentsItems )" yes
rigAssert "the system command runs by its bare name"  "$( rigHelp bare ListDistroProjects )" yes

echo "-- 2. the same names by .fn.sh, so a bare failure is the name --"
rigAssert "the deploy command prints help by .fn.sh"  "$( rigHelp suffixed DeployProjectSsh )" yes
rigAssert "the agents command prints help by .fn.sh"  "$( rigHelp suffixed DistroAgentsItems )" yes
rigAssert "the system command prints help by .fn.sh"  "$( rigHelp suffixed ListDistroProjects )" yes

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ BARE COMMAND NAME CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	echo "  warn: a command runs only by its .fn.sh name, so a member calling it by its bare name gets command not found" >&2
	exit 1
fi
echo "BARE_COMMAND_NAME: OK ($rigPassCount assertions, offline)"
