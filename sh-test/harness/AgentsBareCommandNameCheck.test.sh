#!/usr/bin/env bash
## AgentsBareCommandNameCheck -- a family command runs by its bare name in a shell whose context is set up (epic S12.26,
## task-20261109T1435Z-bare-command-names-run). Two arms: the mechanism, over a rig launcher folder and the path include, and
## the generator, over a rig workspace the source-prepare builder writes.
## Guards: each arm keeps the `.fn.sh` control, so a bare failure reads as the name and not the tool.
## Red: with an include that appends no launcher folder the three bare names print nothing, and a generator that writes
## nothing leaves the rig without a launcher.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigOrigin="${MDLT_ORIGIN:-$MMDAPP/.local}"
rigInclude="$rigOrigin/myx/myx.distro-.local/sh-lib/console-.local-path.include"
rigBuilder="$rigOrigin/myx/myx.distro-source/builders/source-prepare/1902-make-command-launchers-no-delete.sh"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigInclude" ] || rigRefuse "the path include is not at the origin this workspace resolves: $rigInclude"
. "$rigOrigin/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsBareCommandNameCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPath="/usr/bin:/bin:/usr/sbin:/sbin"
rigWs="$rigTmp/ws"
rigLaunchers="$rigWs/.local/distro-command-launchers"
mkdir -p "$rigLaunchers" "$rigWs/source/rig/one/sh-scripts" || exit 1
printf '#!/usr/bin/env bash\necho RIG-CUSTOM-RAN\n' > "$rigWs/source/rig/one/sh-scripts/RigCustom.fn.sh"
printf '#!/usr/bin/env bash\necho RIG-PLAIN-RAN\n' > "$rigWs/source/rig/one/sh-scripts/RigPlain.sh"
chmod 755 "$rigWs/source/rig/one/sh-scripts/RigCustom.fn.sh" "$rigWs/source/rig/one/sh-scripts/RigPlain.sh"
printf '#!/usr/bin/env bash\necho RIG-CONSOLE\n' > "$rigWs/DistroAgentsConsole.sh"
chmod 755 "$rigWs/DistroAgentsConsole.sh"
printf 'rig/one RigCustom %s\nrig/one RigPlain %s\n' "$rigWs/source/rig/one/sh-scripts" "$rigWs/source/rig/one/sh-scripts" > "$rigWs/.local/distro-commands.txt"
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
	env -i PATH="$rigPath" MDLT_ORIGIN="$rigOrigin" MMDAPP="$rigWs" bash -c '
		. "$1" > /dev/null 2>&1 || :
		rigCallName="$3"
		[ "$2" = bare ] || rigCallName="$3.fn.sh"
		case "$( "$rigCallName" --help 2>&1 )" in
			*"syntax:"*) printf yes ;;
			*) printf no ;;
		esac' _ "$rigInclude" "$1" "$2"
}
rigLastPath(){ ## yes where the launcher folder is the last entry of the path the include leaves
	env -i PATH="$rigPath" MDLT_ORIGIN="$rigOrigin" MMDAPP="$rigWs" bash -c '. "$1" ; printf "%s" "${PATH##*:}"' _ "$rigInclude" 2> /dev/null
}

echo "-- 1. a bare name runs, over a launcher folder and the include --"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$rigOrigin/myx/myx.distro-deploy/sh-scripts/DeployProjectSsh.fn.sh" > "$rigLaunchers/DeployProjectSsh"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$rigOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsItems.fn.sh" > "$rigLaunchers/DistroAgentsItems"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$rigOrigin/myx/myx.distro-system/sh-scripts/ListDistroProjects.fn.sh" > "$rigLaunchers/ListDistroProjects"
chmod 755 "$rigLaunchers"/DeployProjectSsh "$rigLaunchers"/DistroAgentsItems "$rigLaunchers"/ListDistroProjects
rigAssert "the deploy command runs by its bare name"   "$( rigHelp bare DeployProjectSsh )" yes
rigAssert "the agents command runs by its bare name"   "$( rigHelp bare DistroAgentsItems )" yes
rigAssert "the system command runs by its bare name"   "$( rigHelp bare ListDistroProjects )" yes
rigAssert "the deploy command prints help by .fn.sh"   "$( rigHelp suffixed DeployProjectSsh )" yes
rigAssert "the agents command prints help by .fn.sh"   "$( rigHelp suffixed DistroAgentsItems )" yes
rigAssert "the system command prints help by .fn.sh"   "$( rigHelp suffixed ListDistroProjects )" yes
rigAssert "the include appends the launcher folder last" "$( rigLastPath )" "$rigLaunchers"
rigAssert "the rig index's command runs by .fn.sh"      "$( env -i PATH="$rigPath" MDLT_ORIGIN="$rigOrigin" MMDAPP="$rigWs" bash -c '. "$1" > /dev/null 2>&1 || : ; RigCustom.fn.sh' _ "$rigInclude" 2> /dev/null )" RIG-CUSTOM-RAN
rigAssert "the rig index's command resolves nowhere by its bare name" "$( rigHelp bare RigCustom )" no
rm -rf "$rigLaunchers"
rigAssert "with no launcher folder the bare name resolves nowhere" "$( rigHelp bare DeployProjectSsh )" no

echo "-- 2. the generator writes one launcher a command, into a folder it rebuilds --"
if [ -f "$rigBuilder" ] ; then
	mkdir -p "$rigLaunchers" || exit 1
	printf '#!/bin/sh\nexit 0\n' > "$rigLaunchers/RigStale"
	chmod 755 "$rigLaunchers/RigStale"
	( set -e -o pipefail ; MMDAPP="$rigWs" MDLT_ORIGIN="$rigOrigin" . "$rigBuilder" ) > "$rigTmp/builder.out" 2> "$rigTmp/builder.err" || {
		cat "$rigTmp/builder.err" >&2
		rigRefuse "the generator failed: $rigBuilder"
	}
	rigAssert "the generator writes a launcher for a .fn.sh row" "$( [ -f "$rigLaunchers/RigCustom" ] && printf yes || printf no )" yes
	rigAssert "that launcher is executable"                     "$( [ -x "$rigLaunchers/RigCustom" ] && printf yes || printf no )" yes
	rigAssert "that launcher runs its command"                  "$( PATH="$rigPath" "$rigLaunchers/RigCustom" 2> /dev/null )" RIG-CUSTOM-RAN
	rigAssert "an index command runs by its bare name over that launcher" "$( env -i PATH="$rigPath" MDLT_ORIGIN="$rigOrigin" MMDAPP="$rigWs" bash -c '. "$1" > /dev/null 2>&1 || : ; RigCustom' _ "$rigInclude" 2> /dev/null )" RIG-CUSTOM-RAN
	rigAssert "the generator writes no launcher for a row that is no .fn.sh" "$( [ -e "$rigLaunchers/RigPlain" ] && printf yes || printf no )" no
	rigAssert "a local command needs no launcher, and the generator writes none" "$( [ -e "$rigLaunchers/RigPlain.sh" ] && printf yes || printf no )" no
	rigAssert "a launcher the rebuild no longer earns is gone"  "$( [ -e "$rigLaunchers/RigStale" ] && printf yes || printf no )" no
	rigAssert "the generator leaves no staging folder behind"   "$( [ -e "$rigLaunchers.stage" ] && printf yes || printf no )" no
else
	rigAssert "the generator stands at $rigBuilder" no yes
fi

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ BARE COMMAND NAME CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2
	echo "  warn: a command runs only by its .fn.sh name, so a member calling it by its bare name gets command not found" >&2
	exit 1
fi
echo "BARE_COMMAND_NAME: OK ($rigPassCount assertions, offline)"
