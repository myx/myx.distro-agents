#!/usr/bin/env bash
## Behavioural check of the guard makers on every harness process (AgentsToolsGitGuardMake, AgentsToolsLnGuardMake,
## AgentsToolsGrepGuardMake): a guard whose text is the same is kept as it stands and read with no process started, and a guard whose
## text differs is written again. The git guard's BASH_ENV file is named by every process that makes the folder, a kept one too, and
## loads no include of the tooling. Offline: a temp workspace of this check alone.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
## The subjects by their functions' names, wherever their includes stand.
rigGitLib="$( grep -l '^AgentsToolsGitGuardMake()' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
rigLinkLib="$( grep -l '^AgentsToolsLnGuardMake()' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigGitLib" ] && [ -f "$rigLinkLib" ] || rigRefuse "no include of the package defines the guard makers"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsGuardKeptNoForkCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
rigGuards="$rigTmp/ws/.local/agents/guard-bin"
mkdir -p "$rigTmp/ws/.local/agents" "$rigTmp/shim" || rigRefuse "the rig folders could not be made"
## A shim before cat on PATH notes each start.
rigReal="$( command -v cat )" || rigRefuse "no cat on PATH"
printf '#!/bin/sh\nprintf "%%s\\n" cat >> "%s"\nexec "%s" "$@"\n' "$rigTmp/cat.log" "$rigReal" > "$rigTmp/shim/cat" && chmod +x "$rigTmp/shim/cat" || rigRefuse "the cat shim could not be written"
rigMake(){ ## makes the three guards as a harness process does, the shim first on PATH; the cat starts are in cat.log
	: > "$rigTmp/cat.log"
	( PATH="$rigTmp/shim:$PATH" MMDAPP="$rigTmp/ws" env -u BASH_ENV -u MDAT_GIT_GUARD_FOLDER -u MDAT_GIT_GUARD_CHAIN bash -c '
		. "$1" && . "$2" || exit 9
		AgentsToolsGitGuardMake "$3" && AgentsToolsLnGuardMake "$3" && AgentsToolsGrepGuardMake "$3"' rig "$rigGitLib" "$rigLinkLib" "$rigGuards" ) > /dev/null 2>&1 \
		|| rigRefuse "the guard makers failed"
}
rigStamps(){ ## the three guards' inode and mtime, so a rewrite is seen
	ls -li "$rigGuards/git" "$rigGuards/ln" "$rigGuards/grep" 2> /dev/null | awk '{ print $1, $7, $8, $9 ; }'
}

echo "-- the first make writes the three guards --"
rigMake
rigAssert "the three guards stand and run" "$( for g in git ln grep ; do [ -x "$rigGuards/$g" ] && printf '%s ' "$g" ; done )" "git ln grep "
touch -t 202001010000 "$rigGuards/git" "$rigGuards/ln" "$rigGuards/grep" || rigRefuse "the guards' stamps could not be set back"
rigBefore="$( rigStamps )"

echo "-- a second make keeps the same guards and starts no process to read them --"
rigMake
rigAssert "no cat was started" "$( awk 'END { print NR ; }' "$rigTmp/cat.log" )" 0
rigAssert "no guard was written again" "$( rigStamps )" "$rigBefore"

echo "-- control: a guard whose text differs is written again --"
printf '# changed\n' >> "$rigGuards/ln" || rigRefuse "the ln guard could not be changed"
rigMake
rigAssert "the changed guard holds no change any more" "$( awk '$0 == "# changed" { seenCount++ ; } END { print seenCount + 0 ; }' "$rigGuards/ln" )" 0

echo "-- a process that finds the folder made still names its BASH_ENV file, and that file loads no include --"
rigEnvNamed="$( ( MMDAPP="$rigTmp/ws" env -u BASH_ENV -u MDAT_GIT_GUARD_FOLDER -u MDAT_GIT_GUARD_CHAIN bash -c '
	. "$1" || exit 9
	AgentsToolsGitGuardMake "$2" > /dev/null 2>&1
	printf "%s" "${BASH_ENV:-none}"' rig "$rigGitLib" "$rigGuards" ) 2> /dev/null )"
rigAssert "the BASH_ENV of a process that kept the folder names its file" "$rigEnvNamed" "$rigGuards/bash-env.sh"
rigAssert "and the file loads no include of the tooling" "$( grep -c 'sh-lib/' "$rigGuards/bash-env.sh" )" 0

echo "-- a guard folder made inside a process that already runs under another guard: a child bash still runs --"
mkdir -p "$rigTmp/guard-a" "$rigTmp/guard-b" || exit 1
rigNested="$( ( env -u BASH_ENV -u MDAT_GIT_GUARD_FOLDER -u MDAT_GIT_GUARD_CHAIN bash -c '
	. "$1" || exit 1
	AgentsToolsGitGuardEnvFile "$2" || exit 1
	AgentsToolsGitGuardEnvFile "$3" || exit 1
	bash -c "printf child-ran" ; printf ":%s" "$?"' rig "$rigGitLib" "$rigTmp/guard-a" "$rigTmp/guard-b" ) 2> /dev/null )"
rigAssert "the child of a process under two guards runs and ends 0" "$rigNested" "child-ran:0"
rigLooped="$( ( env -u BASH_ENV -u MDAT_GIT_GUARD_FOLDER -u MDAT_GIT_GUARD_CHAIN bash -c '
	. "$1" || exit 1
	AgentsToolsGitGuardEnvFile "$2" || exit 1
	MDAT_GIT_GUARD_CHAIN="$2/bash-env.sh" ; export MDAT_GIT_GUARD_CHAIN
	AgentsToolsGitGuardEnvFile "$3" || exit 1
	MDAT_GIT_GUARD_CHAIN="$2/bash-env.sh" BASH_ENV="$3/bash-env.sh" bash -c "printf child-ran" ; printf ":%s" "$?"' rig "$rigGitLib" "$rigTmp/guard-a" "$rigTmp/guard-b" ) 2> /dev/null )"
rigAssert "a chain that names another guard file, inherited from an older process, loads it at most once" "$rigLooped" "child-ran:0"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ GUARD KEPT NO FORK CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'GUARD_KEPT_NO_FORK: OK (%d assertions, offline)\n' "$rigPass"
