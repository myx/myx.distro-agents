#!/usr/bin/env bash
## Check on the headers of the package's *.decl.include files: every function a header names is one its own file defines,
## so a reader who calls what a header lists reaches code that exists.
## Held:
##   1. control: at least one header documents a name, so an empty answer is not an empty run; none at all is refused (6)
##   2. no name a header documents is missing from its file
##   3. red: a constructed header naming a function the file does not define is caught
##   4. green: the same header, naming only the two functions the file defines, is clear
##   5. a name in a sentence of the header is no claim, so prose alone is not caught
## Usage: AgentsSessionStoreHeaderCheck.test.sh [<package root>]   (default: the package at $MDLT_ORIGIN). Offline: it writes only its own rig.
set -u
argRoot=""
case "${1:-}" in --*) ;; "") ;; *) argRoot="$1" ;; esac
if [ -n "$argRoot" ] && [ -d "$argRoot/sh-lib" ] ; then
	scanPackage="$argRoot"
else
	: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set, and no package root was given}"
	scanPackage="$MDLT_ORIGIN/myx/myx.distro-agents"
fi
storeFile="sh-lib/session/AgentsTools.SessionStore.decl.include" ## the name the constructed packages of 3 use
scanRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -d "$scanPackage/sh-lib" ] || scanRefuse "no sh-lib under $scanPackage"
. "$scanPackage/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
scanRig="$( rigTempDir AgentsSessionStoreHeaderCheck )" || exit 1
scanRig="$( cd "$scanRig" && pwd -P )" || exit 1
[ -n "${RIG_KEEP:-}" ] || trap 'chmod -R u+w "$scanRig" 2> /dev/null ; rm -rf -- "$scanRig"' EXIT

## A documented name is a `##` header line whose first word starts `Agents` and whose remainder is empty or a usage tail
## (`<...>` or `--...`), so a sentence naming a function is no claim. A defined name is a definition line at any indent,
## bare or after `function`. `scanNames <file> missing|documented` prints the names of that half, one a line.
scanNames(){
	LC_ALL=C awk -v wantText="$2" -f "$scanPackage/sh-test/session/AgentsSessionStoreHeaderNames.awk" "$1" | LC_ALL=C sort
}

scanPassCount=0
scanFailCount=0
scanAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; scanPassCount=$(( scanPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; scanFailCount=$(( scanFailCount + 1 ))
	fi
}
scanList(){ ## file, half -- the names of that half as one line
	scanNames "$1" "$2" | LC_ALL=C tr '\n' ' ' | sed -e 's/ $//'
}

echo "-- 1. control: the predicate reads the headers and lists what they document --"
scanFileCount="$( find "$scanPackage/sh-lib" -type f -name '*.decl.include' | grep -c . )"
scanNameCount="$( find "$scanPackage/sh-lib" -type f -name '*.decl.include' -exec env LC_ALL=C awk -v wantText=documented -f "$scanPackage/sh-test/session/AgentsSessionStoreHeaderNames.awk" {} + | grep -c . )"
[ "$scanNameCount" -gt 0 ] || scanRefuse "no header of $scanFileCount file(s) documents a name, so there is nothing to hold: retire this check"
printf '  PASS  control: %s documented name(s) in the headers of %s file(s)\n' "$scanNameCount" "$scanFileCount" ; scanPassCount=$(( scanPassCount + 1 ))

echo "-- 2. every function a header names is one its file defines --"
scanAssert "no documented name is missing from its file" \
	"[$( find "$scanPackage/sh-lib" -type f -name '*.decl.include' -exec env LC_ALL=C awk -v wantText=missing -f "$scanPackage/sh-test/session/AgentsSessionStoreHeaderNames.awk" {} + | LC_ALL=C sort | tr '\n' ';' )]" "[]"

echo "-- 3. red then green on a constructed header --"
scanRigHeader(){ ## folder, header body -- a package file holding that header and two definitions
	mkdir -p "$1/sh-lib/session" || return 1
	printf '%s\nAgentsScanOneDefined(){ ## text\n\tprintf %%s one\n}\nAgentsScanTwoDefined(){ ## text\n\tprintf %%s two\n}\n' "$2" \
		> "$1/$storeFile"
}
scanRigHeader "$scanRig/planted" '##
## A constructed header naming one function the file defines and one it does not.
##
## AgentsScanOneDefined <argument>   one the file defines
## AgentsScanThreeMissing <argument>   one the file does not define
##' || scanRefuse "the constructed package could not be written"
scanAssert "red: a documented name the file does not define is caught" \
	"$( scanList "$scanRig/planted/$storeFile" missing )" "AgentsScanThreeMissing"
scanRigHeader "$scanRig/clear" '##
## A constructed header naming only functions the file defines.
##
## AgentsScanOneDefined <argument>   one the file defines
## AgentsScanTwoDefined <argument>   the other the file defines
##' || scanRefuse "the constructed package could not be written"
scanAssert "green: a header naming only defined functions is clear" \
	"$( scanList "$scanRig/clear/$storeFile" missing )" ""
printf '## AgentsScanFourAbsent appears in this sentence only, and claims nothing.\nAgentsScanOneDefined(){ ## text\n\tprintf %%s one\n}\n' \
	> "$scanRig/clear/$storeFile" || scanRefuse "the constructed package could not be written"
scanAssert "a name in a sentence is no claim, so prose alone is not caught" \
	"$( scanList "$scanRig/clear/$storeFile" missing )" ""

## The inner run skips this case, so a control that stops refusing fails here and does not recurse.
if [ -z "${SCAN_INNER_RUN:-}" ] ; then
	mkdir -p "$scanRig/silent/sh-lib" "$scanRig/silent/sh-test/session" "$scanRig/silent/sh-test/check-fixtures" \
		&& cp "$scanPackage/sh-test/session/AgentsSessionStoreHeaderNames.awk" "$scanRig/silent/sh-test/session/" \
		&& cp "$scanPackage/sh-test/check-fixtures/rig-temp.include.sh" "$scanRig/silent/sh-test/check-fixtures/" \
		&& printf '## A header that names no function.\nAgentsScanOneDefined(){ ## text\n\tprintf %%s one\n}\n' > "$scanRig/silent/sh-lib/Silent.decl.include" \
		|| scanRefuse "the constructed package could not be written"
	scanInnerStatus=0
	scanInnerText="$( SCAN_INNER_RUN=1 bash "$0" "$scanRig/silent" 2>&1 )" || scanInnerStatus=$?
	case "$scanInnerStatus $scanInnerText" in
		'1 '*'documents a name'*) scanInnerText=refused ;;
	esac
	scanAssert "red: a package whose headers name nothing is refused" "$scanInnerText" refused
fi

if [ "$scanFailCount" -ne 0 ] ; then
	echo "⛔ SESSION STORE HEADER CHECK FAILED: $scanFailCount of $(( scanPassCount + scanFailCount )) assertion(s)" >&2
	echo "  fix:  the header of the file named above -- never the assertion" >&2
	exit 1
fi
printf 'SESSION_STORE_HEADER: OK (%d assertions, offline)\n' "$scanPassCount"
