#!/usr/bin/env bash
## Behavioural check on the Tools root of the console’s Magic Team block, run rather than read: the parts that the projects of the workspace bring, with a made-up one (manager-screen.tools-part.sh).
## Held: Tools stands after Products; with no part it says so in one sentence; a part has a row by its id, and the left window draws the answer of its first call; inside it stands a row for each described call, a read with nothing to fill in showing its answer and any other what it asks for;
## each kind of block is drawn, what is hidden stays out, and a block or an answer written wrong says so while the screen goes on; the screen names no part. Each read is the real `--part-list` and `--part-call` of the real dispatcher.
## Offline: a rig workspace and team-data store of this check’s own, the real dispatcher, and no session of this machine.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenToolsLiveCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rm -rf -- "$rigTmp"' EXIT
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.live-rig.include.sh" || exit 1
rigLiveSetup
trap 'rigLiveEnd ; rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigHold(){ ## what is asserted, drive, the words the frame holds...
	local holdName="$1" holdDrive="$2" holdWord holdMissing=""
	shift 2
	for holdWord in "$@" ; do
		[ "$( rigLiveHolds "$holdDrive" "$holdWord" )" = yes ] || holdMissing+="[$holdWord]"
	done
	rigAssert "$holdName" "$holdMissing" ""
}
rigDrive(){ ## tag, the rest of the script as printf text -- the screen at Tools, with its rows read
	rigLiveWhere "$1"
	printf '%b' "turn\nwait list 10\nroot magic-team\nturn\nat magic-team\nturn\nrowids KIDS\nat @tools\nwait list 20\nturn\n$2" | rigLiveDrive
}
rigIds(){ ## drive, tag -- the ids the driver printed on its `<tag>=` line of that drive
	LC_ALL=C sed -n "s/^$2=//p" "$rigTmp/screen-$1.out" | sed -n 1p
}

mkdir -p "$rigTmp/bin" "$rigWs/source/myx/web-gauge/data/portal"
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$rigCommon" > "$rigTmp/bin/myx.common" ; chmod +x "$rigTmp/bin/myx.common"
printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf"
printf 'Name: myx/web-gauge\nKeywords: nothing\n' > "$rigWs/source/myx/web-gauge/project.inf"

echo "-- 1. no project brings a part --"
rigDrive none 'show PAGE\n'
rigAssert "Tools stands after Products and before Routines" "$( rigIds none KIDS )" ".. activity launch team teamdata contacts rigclients products tools routines planning schedule"
rigHold "with no part it says so, in one sentence" none "No project of this workspace brings a tool."

echo "-- 2. a part, its first answer and its calls --"
printf 'Name: myx/web-gauge\nDeclares: magic-team:part:gauge:data/portal\n' > "$rigWs/source/myx/web-gauge/project.inf"
printf 'part\tHall gauges\tline\ttier-client\ncall\thome\tread\ttier-client\ncall\tfacts\tread\ttier-client\ncall\tviews\tread\ttier-client\ncall\tlate\tread\ttier-client\ncall\todd\tread\ttier-client\ncall\tset\twrite\ttier-client\nabout\tfacts\tFacts of a gauge\nabout\tviews\tReads as a chart\nabout\tlate\tLate reads\nfield\tlate\tsince\ttext\trequired\t\tSince when\nabout\todd\tAn odd answer\nabout\tset\tSets a gauge\nfield\tset\tlevel\tchoice\trequired\tlow,high\tNew level\nfield\tset\tnote\ttext\toptional\t\tA note\n' > "$rigWs/source/myx/web-gauge/data/portal/part.list"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.tools-part.sh" "$rigWs/source/myx/web-gauge/data/portal/part.sh"
rigDrive rows 'rowids IDS\nshow LEVEL\nkeys DOWN\nturn\nwait view 20\nturn\nshow PAGE\nkeys ENTER\nturn\nrowids CALLS\n'
rigAssert "a row a part, by its id, after the way up" "$( rigIds rows IDS )" ".. gauge"
rigHold "the row and the table name the part as its project does" rows "Hall gauges"
rigHold "the answer of the first call is drawn: its title, the names of its columns, its cells" rows "Gauges of the hall" "Read at" "Size" "north" "south" "2.0K" "512B"
rigHold "a moment is written in the time of the machine" rows "$( env -u TZ "$rigPython" -c 'import time ; print(time.strftime("%Y-%m-%d %H:%M", time.localtime(1790000000)))' )"
rigAssert "a hidden column stays out" "$( rigLiveHolds rows 'unseen-cell' )" "no"
rigAssert "inside the part a row for each described call, in the order of its list" "$( rigIds rows CALLS )" ".. facts views late odd set"
rigAssert "the parts and the first answer were each asked once" "$( rigLiveCalls '^--part-list$' rows ) $( rigLiveCalls '^--part-call gauge home$' rows )" "1 1"

echo "-- 3. the calls inside a part --"
rigCall(){ ## tag, how many rows down the call stands
	rigDrive "$1" "keys DOWN\nturn\nkeys ENTER\nturn\nkeys$( printf ' DOWN%.0s' $( seq 1 "$2" ) )\nturn\nwait view 20\nturn\nshow PAGE\nget PAGE\n"
}
rigCall facts 1
rigHold "a message with its detail, a record by its labels, and figures" facts "The north gauge is old." "It was made long ago." "North" "State" "open" "Load" "1h 1m" "Hall side" "Gauges" "2 of three"
rigAssert "a hidden field stays out" "$( rigLiveHolds facts 'unseen-field' )" "no"
rigHold "a kind the screen does not know shows its text, and a block written wrong says so while the next one stands" facts "A dial reads seven." "This block could not be drawn." "After the broken one."
rigCall views 2
rigHold "a chart with its labels, Markdown, an option with its block, and the names of a form and a menu" views "Reads of the days" "1 mon" "0.5" "one" "Read the manual first." "Older reads" "Nothing older." "Set a gauge" "Start again"
rigCall late 3
rigHold "a read that has something to fill in shows what it asks for" late "Late reads" "Since when" "text, required"
rigCall odd 4
rigHold "an answer that is no list of blocks says so" odd "The tool answered in a form the screen does not know."
rigCall set 5
rigHold "a call that writes shows what it asks for" set "Sets a gauge" "New level" "low, high" "A note"
rigAssert "neither the read with a field nor the call that writes was made" "$( rigLiveCalls '^--part-call gauge late' late ) $( rigLiveCalls '^--part-call gauge set' set )" "0 0"

echo "-- 4. the screen names no part --"
rigNamed=""
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsManagerScreen.Tools.py" ] || rigRefuse "the part of the screen that draws Tools is not at the origin"
for rigPart in $( LC_ALL=C sed -n 's/.*magic-team:part:\([a-z0-9-]*\):.*/\1/p' "$MDLT_ORIGIN"/myx/*/project.inf "$MDLT_ORIGIN"/myx/*/*/project.inf ) gauge ; do
	rigNamed+="$( grep -l -i -w -e "$rigPart" "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/manager/AgentsManagerScreen.Tools.py" || : )"
done
rigAssert "the root Tools names no part of any project" "$rigNamed" ""

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN TOOLS LIVE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_TOOLS_LIVE: OK (%d assertions, the real dispatcher)\n' "$rigPassCount"
