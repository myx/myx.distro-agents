#!/usr/bin/env bash
## Behavioural check of the guard makers on every harness process (AgentsToolsGitGuardMake, AgentsToolsLnGuardMake,
## AgentsToolsGrepGuardMake): a guard whose text is the same is kept as it stands and read with no process started, and a guard whose
## text differs is written again. Offline: a temp workspace of this check alone.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
## The subjects by their functions' names, wherever their includes stand.
rigGitLib="$( LC_ALL=C grep -l '^AgentsToolsGitGuardMake()' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
rigLinkLib="$( LC_ALL=C grep -l '^AgentsToolsLnGuardMake()' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigGitLib" ] && [ -f "$rigLinkLib" ] || rigRefuse "no include of the package defines the guard makers"
rigTmp="$( mktemp -d "$MMDAPP/.local/temp/mdat-tests/AgentsGuardKeptNoForkCheck.XXXXXX" )" || exit 1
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
	ls -li "$rigGuards/git" "$rigGuards/ln" "$rigGuards/grep" 2> /dev/null | LC_ALL=C awk '{ print $1, $7, $8, $9 ; }'
}

echo "-- the first make writes the three guards --"
rigMake
rigAssert "the three guards stand and run" "$( for g in git ln grep ; do [ -x "$rigGuards/$g" ] && printf '%s ' "$g" ; done )" "git ln grep "
touch -t 202001010000 "$rigGuards/git" "$rigGuards/ln" "$rigGuards/grep" || rigRefuse "the guards' stamps could not be set back"
rigBefore="$( rigStamps )"

echo "-- a second make keeps the same guards and starts no process to read them --"
rigMake
rigAssert "no cat was started" "$( LC_ALL=C awk 'END { print NR ; }' "$rigTmp/cat.log" )" 0
rigAssert "no guard was written again" "$( rigStamps )" "$rigBefore"

echo "-- control: a guard whose text differs is written again --"
printf '# changed\n' >> "$rigGuards/ln" || rigRefuse "the ln guard could not be changed"
rigMake
rigAssert "the changed guard holds no change any more" "$( LC_ALL=C awk '$0 == "# changed" { seen++ ; } END { print seen + 0 ; }' "$rigGuards/ln" )" 0

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ GUARD KEPT NO FORK CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'GUARD_KEPT_NO_FORK: OK (%d assertions, offline)\n' "$rigPass"
