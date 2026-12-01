#!/usr/bin/env bash
## Behavioural check of the home a place's `~` resolves under (LocalToolsPlacesHome, myx.distro-.local LocalTools.Places.include), on the
## tool-call path: where neither MDCI_HOME nor getent can name the owner's home, HOME is the answer and no stat is started; where one of
## them can, the owner's home is taken while the workspace lies in it. Offline: PATH is a rig folder of wrappers only, so getent is there
## only where the rig puts its stand-in.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:=$MMDAPP/.local}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
## The subject by its function's name, wherever its include stands.
rigLib="$( LC_ALL=C grep -l '^LocalToolsPlacesHome()' "$MDLT_ORIGIN"/myx/myx.distro-.local/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigLib" ] || rigRefuse "no include of the .local package defines LocalToolsPlacesHome"
rigTmp="$( mktemp -d "$MMDAPP/.local/temp/mdat-tests/AgentsPlacesHomeLookupCheck.XXXXXX" )" || exit 1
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
mkdir -p "$rigTmp/bin" "$rigTmp/ws" "$rigTmp/home" || rigRefuse "the rig folders could not be made"
## A wrapper for each command the lookup may start, noting each start, then running the real one by its own path.
for rigTool in stat cut ; do
	rigReal="$( command -v "$rigTool" )" || rigRefuse "no $rigTool on PATH"
	printf '#!/bin/sh\nprintf "%%s\\n" "%s" >> "%s"\nexec "%s" "$@"\n' "$rigTool" "$rigTmp/starts" "$rigReal" > "$rigTmp/bin/$rigTool" || rigRefuse "the $rigTool wrapper could not be written"
	chmod +x "$rigTmp/bin/$rigTool" || rigRefuse "the $rigTool wrapper could not be made runnable"
done
rigHome(){ ## extra environment words... -- the home the lookup prints, its stat starts noted in starts
	: > "$rigTmp/starts"
	env -i PATH="$rigTmp/bin" HOME="$rigTmp/home" MMDAPP="$rigTmp/ws" "$@" "$BASH" -c '. "$1" && LocalToolsPlacesHome' rig "$rigLib"
}
rigStatStarts(){
	LC_ALL=C awk '/^stat$/ { statCount++ ; } END { print statCount + 0 ; }' "$rigTmp/starts"
}

echo "-- no MDCI_HOME and no getent: HOME, and no stat --"
rigAssert "the home is HOME" "$( rigHome )" "$rigTmp/home"
rigAssert "no stat was started" "$( rigStatStarts )" 0

echo "-- MDCI_HOME names a home the workspace lies in: that home --"
rigAssert "the home is MDCI_HOME" "$( rigHome MDCI_HOME="$rigTmp" )" "$rigTmp"
rigAssert "control: the owner was read by stat" "$( [ "$( rigStatStarts )" -gt 0 ] && printf 'seen' )" "seen"

echo "-- getent names the owner's home: that home --"
printf '#!/bin/sh\nprintf "rig-owner:x:1:1::%s:/bin/sh\\n"\n' "$rigTmp" > "$rigTmp/bin/getent" && chmod +x "$rigTmp/bin/getent" || rigRefuse "the getent stand-in could not be written"
rigAssert "the home is the owner's home from getent" "$( rigHome )" "$rigTmp"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ PLACES HOME LOOKUP CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'PLACES_HOME_LOOKUP: OK (%d assertions, offline, temp workspace only)\n' "$rigPassCount"
