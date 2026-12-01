#!/usr/bin/env bash
## Behavioural check of the question normaliser the earlier-answer lookup and the Decisions readers compare by (AgentsToolsDecisionsNorm):
## lower case, every run of other characters one space, no space at either end, lines joined as they stand, in one process. Offline.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
## The subject by its function's name, wherever its include stands.
rigLib="$( LC_ALL=C grep -l '^AgentsToolsDecisionsNorm()' "$MDLT_ORIGIN"/myx/myx.distro-agents/sh-lib/*/*.include 2> /dev/null )"
[ -f "$rigLib" ] || rigRefuse "no include of the package defines AgentsToolsDecisionsNorm"
rigTmp="$( mktemp -d "$MMDAPP/.local/temp/mdat-tests/AgentsDecisionsNormCheck.XXXXXX" )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
rigPass=0 ; rigFail=0
rigAssert(){ ## what, got, want
	if [ "$2" = "$3" ] ; then printf '  PASS  %s\n' "$1" ; rigPass=$(( rigPass + 1 ))
	else printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFail=$(( rigFail + 1 )) ; fi
}
mkdir -p "$rigTmp/shim" || rigRefuse "the shim folder could not be made"
## A shim before each text tool on PATH notes its start.
for rigTool in tr sed awk ; do
	rigReal="$( command -v "$rigTool" )" || rigRefuse "no $rigTool on PATH"
	printf '#!/bin/sh\nprintf "%%s\\n" "%s" >> "%s"\nexec "%s" "$@"\n' "$rigTool" "$rigTmp/starts" "$rigReal" > "$rigTmp/shim/$rigTool" && chmod +x "$rigTmp/shim/$rigTool" || rigRefuse "the $rigTool shim could not be written"
done
rigNorm(){ ## text -- the normalised text, the shim first on PATH
	( PATH="$rigTmp/shim:$PATH" bash -c '. "$1" || exit 9 ; AgentsToolsDecisionsNorm "$2"' rig "$rigLib" "$1" )
}

rigAssert "case, punctuation and the ends" "$( rigNorm 'Should the rig KEEP the vendor-contract clause?' )" "should the rig keep the vendor contract clause"
rigAssert "runs of other characters at both ends" "$( rigNorm '  --Leading and trailing--  ' )" "leading and trailing"
rigAssert "lines joined as they stand" "$( rigNorm 'two
lines here' )" "twolines here"
rigAssert "an empty text stays empty" "$( rigNorm '' )" ""
rigAssert "bytes beyond ASCII are other characters" "$( rigNorm 'ÄÖ äö mixed 123_x' )" "mixed 123 x"
: > "$rigTmp/starts"
rigNorm 'One more question, to count the starts?' > /dev/null
rigAssert "one process a text: no tr and no sed, one awk" "$( LC_ALL=C awk '{ startCount[$1]++ ; } END { printf "tr=%d sed=%d awk=%d", startCount["tr"], startCount["sed"], startCount["awk"] ; }' "$rigTmp/starts" )" "tr=0 sed=0 awk=1"

if [ "$rigFail" -ne 0 ] ; then
	echo "⛔ DECISIONS NORM CHECK FAILED: $rigFail of $(( rigPass + rigFail )) assertion(s)" >&2 ; exit 1
fi
printf 'DECISIONS_NORM: OK (%d assertions, offline)\n' "$rigPass"
