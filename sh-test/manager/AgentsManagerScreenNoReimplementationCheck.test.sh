#!/usr/bin/env bash
# ^^^ for syntax checking in the editor only
##
## Behavioural check on the console app's no-reimplementation floor (S7 audit, sketch 14.1): no manager
## screen part reads a distro index file directly or calls an All*.fn.sh method. The parts ask the
## tooling's own operations (for example ListDistroProjects) instead.
## Offline: reads the source tree only; no operation is called.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigAgents="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager"
rigLocal="$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/manager"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -d "$rigAgents" ] || rigRefuse "the agents manager folder is missing"
[ -d "$rigLocal" ] || rigRefuse "the local manager folder is missing"

rigPass=0
rigFail=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 ))
	fi
}
## The code lines that name a distro index file or call an All*.fn.sh program, comments left out.
rigHits(){
	LC_ALL=C grep -RInE 'All[A-Za-z0-9]+[.]fn[.]sh|distro-(projects|commands|declares)[.]txt' "$rigAgents" "$rigLocal" 2>/dev/null \
		| LC_ALL=C awk -F: '{ lineText = $0 ; sub(/^[^:]*:[^:]*:/, "", lineText) ; if (lineText !~ /^[[:space:]]*#/) print ; }' || :
}
rigHitsFound="$( rigHits )"
rigAssert "no manager part reads a distro index or calls an All*.fn.sh method" "$( printf '%s' "$rigHitsFound" | awk 'NF { hitCount++ ; } END { print hitCount + 0 ; }' )" "0"
if [ -n "$rigHitsFound" ] ; then
	printf '%s\n' "$rigHitsFound"
fi

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN NO-REIMPLEMENTATION CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2
	exit 1
fi
printf 'MANAGER_SCREEN_NO_REIMPLEMENTATION: OK (%d assertions, offline)\n' "$rigPass"
