#!/usr/bin/env bash
## Behavioural check: the tool declarations parse the way each reader takes them (AgentsHarnessTools.json). The harness
## wire loads the file whole, and the MCP mirror (AgentsHarnessMcpMirror.sh) renders it. Held:
##   1. SOURCED: the wire sources with nothing on stderr, and its declarations parse as a JSON list of tools
##   2. MIRRORED: the mirror's answer parses too
##   3. THE TWO AGREE: the same tool names, in the same order
##   4. THE CONTROL: a copy with one comma between two declarations dropped fails to parse, so this check can fail
##   5. THE ASK TOOLS: AskQuestion and ConfirmReadback each carry the sentence that says when not to ask
## Offline: nothing outside this rig's own temp folder is written.
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}"
rigHere="${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib"
rigWire="$rigHere/harness/AgentsOpenAiChatWire.sh"
rigMirror="$rigHere/harness/AgentsHarnessMcpMirror.sh"
rigTools="$rigHere/harness/AgentsHarnessTools.json"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -f "$rigWire" ] && [ -f "$rigTools" ] || rigRefuse "the wire or the tool declarations are not at the origin"
[ -f "$rigMirror" ] || rigRefuse "the MCP mirror is not at the origin: $rigMirror"
command -v python3 > /dev/null 2>&1 || rigRefuse "no python3 on this machine, which reads the JSON"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsHarnessToolDeclarationsCheck )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT

rigPassCount=0 rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		rigPassCount=$(( rigPassCount + 1 )) ; printf '  PASS  %s\n' "$1"
	else
		rigFailCount=$(( rigFailCount + 1 )) ; printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3"
	fi
}
rigSourced(){ ## wire file, result name -- sources the file as the harness does, in a shell of its own; the JSON and stderr to files
	env -i PATH="/usr/bin:/bin" MDLT_ORIGIN="$MDLT_ORIGIN" bash -c '. "$1" ; printf "%s" "${harnessToolsJson:-}"' _ "$1" > "$rigTmp/$2.json" 2> "$rigTmp/$2.err"
}
rigNames(){ ## json file -- the tool names, one a line, or the word broken; a tool is the wire's {"function":{"name"}} or the mirror's {"name"}
	python3 -I -c 'import json, sys
try:
    tools = json.load( open( sys.argv[1] ) )
    print( "\n".join( ( t["function"] if "function" in t else t )["name"] for t in tools ) if tools else "broken" )
except Exception:
    print( "broken" )' "$1"
}

echo "-- 1. sourced, as the harness takes it --"
rigSourced "$rigWire" sourced
rigAssert "the declarations source with nothing on stderr" "$(( $( wc -c < "$rigTmp/sourced.err" ) ))" "0"
rigNames "$rigTmp/sourced.json" > "$rigTmp/sourced.names"
rigAssert "they parse as a JSON list of tools" "$( grep -c -x -F broken "$rigTmp/sourced.names" || : ):$( [ "$( wc -l < "$rigTmp/sourced.names" )" -gt 0 ] && printf some || printf none )" "0:some"

echo "-- 2. mirrored, as the MCP server takes it --"
bash "$rigMirror" "$rigTools" > "$rigTmp/mirror.json" 2> "$rigTmp/mirror.err"
rigNames "$rigTmp/mirror.json" > "$rigTmp/mirror.names"
rigAssert "the mirror's answer parses" "$( grep -c -x -F broken "$rigTmp/mirror.names" || : )" "0"

echo "-- 3. the two readers agree --"
rigAssert "the same tool names, in the same order" "$( cmp -s "$rigTmp/sourced.names" "$rigTmp/mirror.names" && printf same || printf differ )" "same"

echo "-- 4. the control: one dropped comma breaks the list --"
LC_ALL=C awk 'doneFlag == 0 && /\},$/ { sub( /,$/, "" ) ; doneFlag = 1 ; } { print ; }' "$rigTools" > "$rigTmp/broken-tools.json"
rigAssert "the copy is one byte shorter than the file" "$(( $( wc -c < "$rigTools" ) - $( wc -c < "$rigTmp/broken-tools.json" ) ))" "1"
rigAssert "the copy no longer parses" "$( rigNames "$rigTmp/broken-tools.json" | sed -n 1p )" "broken"

echo "-- 5. the two ask tools say when not to ask --"
rigDescription(){ ## json file, tool name -- that tool's description, or the word missing
	python3 -I -c 'import json, sys
try:
    for tool in json.load( open( sys.argv[1] ) ):
        if tool["function"]["name"] == sys.argv[2]:
            print( tool["function"]["description"] )
            sys.exit( 0 )
except Exception:
    pass
print( "missing" )' "$1" "$2"
}
rigAskText="$( rigDescription "$rigTmp/sourced.json" AskQuestion )"
rigReadbackText="$( rigDescription "$rigTmp/sourced.json" ConfirmReadback )"
rigAssert "AskQuestion asks only where nothing else gives the answer" "$( printf '%s\n' "$rigAskText" | grep -c -F -- 'only a person holds, and nothing in the task, the records or your tools gives it. Otherwise take the sensible default and say so.' || : )" "1"
rigAssert "ConfirmReadback is for what cannot be undone" "$( printf '%s\n' "$rigReadbackText" | grep -c -F -- 'before you act on it, and wait for the answer. Use it where a wrong reading would cost what cannot be undone, or where the person asked to confirm first. A clear instruction needs no readback.' || : )" "1"

printf 'RESULT: %s passed, %s failed\n' "$rigPassCount" "$rigFailCount"
[ "$rigFailCount" = 0 ]
