#!/usr/bin/env bash
## Behavioural check on what the tools of projects bring to the lists of the console, run rather than read, with made-up ones: `--part-gather`, the folder From Tools of Pending Questions and that of the Dashboard.
## Held: the operation asks every tool that brings the place wanted, side by side, and one that refuses or fails says so in its place while the others stand; a word that is no place is refused.
## Held as well: what a tool knows stands in a folder of Contacts, and on the page of the contact or the product that it leads to; it opens only by a call it names.
## Held too: both folders stand only while a tool has something for them; what waits is counted with what needs attention, the longest waiting first; Enter opens an entry by the call it names, else by the first call of its tool, and a call that writes asks first; the panels of each tool stand under its name, and Enter goes to the tool.
## Offline: a rig workspace and team-data store of this check’s own, the real dispatcher, and no session of this machine.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsManagerScreenToolPlacesLiveCheck )" || exit 1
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
rigDrive(){ ## tag, the rest of the script as printf text -- the screen on its Dashboard, once the tools were asked what waits
	rigLiveWhere "$1"
	printf '%b' "size 200 60\nroot dashboard\nturn\nwait list 20\nwait toolwaits 60\nturn\n$2" | rigLiveDrive
}
rigIds(){ ## drive, tag -- the ids the driver printed on its `<tag>=` line of that drive
	LC_ALL=C sed -n "s/^$2=//p" "$rigTmp/screen-$1.out" | sed -n 1p
}
rigTooling(){ ## the command script, its words...
	( cd "$rigWs" && env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" MDAT_SKILLSET_ROOT="$rigHome/skills" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/$1" "${@:2}" ) 2> "$rigTmp/tooling.err"
}
rigGathered(){ ## the place -- each tool with what it brought: how many entries or blocks, or why there is none
	rigTooling DistroAgentsTools.fn.sh --part-gather "$1" | "$rigPython" -c 'import json, sys
gatheredFrame = json.load(sys.stdin)
print(gatheredFrame["command"], gatheredFrame["arguments"]["place"], *["%s:%s" % (onePart["id"], onePart.get("fault") or (json.dumps(onePart["answer"].get("entries", onePart["answer"].get("blocks")))[:9] if "answer" in onePart else "-")) for onePart in gatheredFrame["arguments"]["parts"]], sep="|")' 2>&1
}

mkdir -p "$rigTmp/bin" "$rigWs/source/myx/web-gauge/data/portal"
rigCommon="$( command -v myx.common )" || rigRefuse "myx.common is not on the path of this check"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$rigCommon" > "$rigTmp/bin/myx.common" ; chmod +x "$rigTmp/bin/myx.common"
printf 'Name: myx\n' > "$rigWs/source/myx/repository.inf"
printf 'Name: myx/web-gauge\nKeywords: nothing\n' > "$rigWs/source/myx/web-gauge/project.inf"

echo "-- 1. no tool brings anything --"
rigDrive none 'show FIRST\nkeys ENTER\nturn\nrowids PANELS\nat @pending\nturn\nwait list 20\nturn\nrowids KIDS\n'
rigAssert "neither the Dashboard nor Pending Questions has the folder" "$( rigIds none PANELS | grep -c -w from-tools ) $( rigIds none KIDS | grep -c -w from-tools )" "0 0"
rigAssert "and nothing of tools needs attention" "$( rigLiveHolds none 'From Tools' )" "no"

echo "-- 2. what the operation gathers --"
rigPart(){ ## id, name, the rest of its list as printf text
	mkdir -p "$rigWs/source/myx/web-gauge/data/$1"
	printf "part\t$2\tline\ttier-client\ncall\thome\tread\ttier-client\n$3" > "$rigWs/source/myx/web-gauge/data/$1/part.list"
	printf 'Declares: magic-team:part:%s:data/%s\n' "$1" "$1" >> "$rigWs/source/myx/web-gauge/project.inf"
}
printf 'Name: myx/web-gauge\n' > "$rigWs/source/myx/web-gauge/project.inf"
rigPart gauge 'Hall gauges' 'call\tset\twrite\ttier-client\nabout\tset\tSets a gauge\nfield\tset\tlevel\ttext\trequired\t\tNew level\ncall\twaits\tread\ttier-client\ninbox\twaits\ncall\tday\tread\ttier-client\ndashboard\tday\ncall\tknown\tread\ttier-client\ndirectory\tknown\n'
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.tools-part.sh" "$rigWs/source/myx/web-gauge/data/gauge/part.sh"
rigPart lamp Lamps ''
rigPart door Doors 'call\twaits\tread\ttier-client\ninbox\twaits\ncall\tknown\tread\ttier-client\ndirectory\tknown\n'
rigPart kiln Kiln 'call\twaits\tread\ttier-client\ninbox\twaits\ncall\tday\tread\ttier-client\ndashboard\tday\ncall\tknown\tread\ttier-client\ndirectory\tknown\n'
rigPart vent Vents 'call\twaits\tread\ttier-client\ninbox\twaits\n'
printf 'printf %%s "{\\"blocks\\":[]}"\n' > "$rigWs/source/myx/web-gauge/data/lamp/part.sh"
printf 'printf %%s "{\\"entries\\":7}"\n' > "$rigWs/source/myx/web-gauge/data/vent/part.sh"
## the doors and the kiln each wait for the start of the other, and fail where it does not come
rigMeet='meetTurn=0 ; : > "$MMDAPP/.local/temp/met.%s" ; while [ ! -f "$MMDAPP/.local/temp/met.%s" ] ; do meetTurn=$(( meetTurn + 1 )) ; [ "$meetTurn" -lt 100 ] || exit 4 ; sleep 0.1 ; done\n'
{ printf '[ "$1" != known ] || { printf %%s "{\\"nodes\\":[{\\"id\\":\\"d\\",\\"name\\":\\"Front door\\",\\"note\\":\\"locked\\",\\"edges\\":[{\\"name\\":\\"Stands in\\",\\"group\\":\\"halls\\"}]}]}" ; exit ; }\n' ; printf "$rigMeet" door kiln ; printf 'printf %%s "{\\"entries\\":[{\\"id\\":\\"a/b\\",\\"name\\":\\"Door is stuck\\",\\"since\\":1780000000},{\\"name\\":\\"No id\\"}]}"\n' ; } > "$rigWs/source/myx/web-gauge/data/door/part.sh"
{ printf '[ "$1" = waits ] || exit 3\n' ; printf "$rigMeet" kiln door ; printf 'echo "the kiln is cold" >&2 ; exit 10\n' ; } > "$rigWs/source/myx/web-gauge/data/kiln/part.sh"
printf 'Declares: magic-team:product:halls\nDeclares: magic-team:product:roofs\n' >> "$rigWs/source/myx/web-gauge/project.inf"
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"
rigDigest="$( rigTooling DistroAgentsContacts.fn.sh --access-projects | LC_ALL=C awk -F '\t' '$1 == "myx/web-gauge" { print $3 ; }' )"
rigTooling DistroAgentsContacts.fn.sh --access-project-approve myx/web-gauge "$rigDigest" || rigRefuse "the project could not be approved: $( < "$rigTmp/tooling.err" )"
rigTooling DistroAgentsContacts.fn.sh --collect-organisation --id acme --name Acme > /dev/null || rigRefuse "the organisation could not be made: $( < "$rigTmp/tooling.err" )"
rigTooling DistroAgentsContacts.fn.sh --collect-contact --id kay --name 'Kay Admin' --organisation acme --reached-by magic-tester --email kay@example.org > /dev/null || rigRefuse "the contact could not be made: $( < "$rigTmp/tooling.err" )"
rigTooling DistroAgentsContacts.fn.sh --collect-contact --id lee --name 'Lee Guest' --organisation acme --reached-by magic-tester --email lee@example.org > /dev/null || rigRefuse "the contact could not be made: $( < "$rigTmp/tooling.err" )"
rm -f -- "$rigWs/.local/.agents/magic-team.agent.env"
rigAssert "each tool gives what waits, a refusal says its reason, and one that brings nothing there is not asked" "$( rigGathered inbox )" 'parts-gathered|inbox|gauge:[{"id": "|lamp:-|door:[{"id": "|kiln:the kiln is cold|vent:7'
rigAssert "a program that breaks says no more than that" "$( rigGathered dashboard )" 'parts-gathered|dashboard|gauge:[{"kind":|lamp:-|door:-|kiln:its program failed|vent:-'
rigAssert "a word that is no place is refused, and so is none" "$( for rigWord in cellar '' ; do rigTooling DistroAgentsTools.fn.sh --part-gather $rigWord ; printf '%s %s;' "$?" "$( LC_ALL=C sed 's/.*: syntax/syntax/' "$rigTmp/tooling.err" )" ; done )" "1 syntax is inbox|dashboard|directory;1 syntax is inbox|dashboard|directory;"

echo "-- 3. what waits, among the questions --"
rigDrive waits 'show FIRST\nat @pending\nturn\nwait list 20\nturn\nrowids KIDS\nshow PENDING\nat @pending from-tools\nwaitrows 5 60\nrowids LEVEL\nshow LEVEL\nkeys DOWN\nturn\nshow DOOR\nkeys DOWN\nturn\nshow NORTH\nkeys DOWN DOWN\nturn\nshow WRONG\nkeys DOWN\nturn\nshow KILN\nkeys DOWN\nturn\nshow VENT\n'
rigHold "the Dashboard counts it with what needs attention" waits "From Tools"
rigAssert "the count is that of the entries, a tool that gave none left out" "$( LC_ALL=C grep '^FIRST|' "$rigTmp/screen-waits.out" | LC_ALL=C grep -c -E 'From Tools +3, since' )" "1"
rigAssert "the folder stands in Pending Questions" "$( rigIds waits KIDS | grep -c -w from-tools )" "1"
rigAssert "the longest waiting is first, one of no known time after them, and a tool that could not be read last" "$( rigIds waits LEVEL )" ".. door:a%2Fb gauge:n gauge:s door: kiln: vent:"
rigHold "an entry shows its tool, its note and its words" waits "Door is stuck" "Doors" "North is broken" "Hall gauges" "two halls" "It reads nothing."
rigAssert "an entry written wrong is told, and the others of its tool stand" "$( LC_ALL=C grep -c "^WRONG|.*Doors could not be read: an entry of it is written wrong" "$rigTmp/screen-waits.out" )" "1"
rigHold "a tool that refused, or answered in a wrong form, says so" waits "Kiln could not be read: the kiln is cold" "Vents could not be read: it answered in a form the screen does not know"
rigAssert "the tools were asked once for all of it" "$( rigLiveCalls '^--part-gather inbox$' waits )" "1"

echo "-- 4. an entry is opened --"
rigOpen(){ ## tag, how many rows down the entry stands, the rest of the script
	rigDrive "$1" "at @pending from-tools\nwaitrows 5 60\nkeys$( printf ' DOWN%.0s' $( seq 1 "$2" ) )\nturn\n$3"
}
rigOpen south 3 'keys ENTER\nwait action 30\nturn\nshow PAGE\nkeys o\nget OFFERS\n'
rigHold "one that names no call opens by the first call of its tool" south "Gauges of the hall"
rigAssert "that call was made once" "$( rigLiveCalls '^--part-call gauge home --from-stdin$' south )" "1"
rigAssert "what its answer offers opens there as it does under Tools" "$( rigLiveVal OFFERS dialogTitle south )" "What the answer offers"
rigOpen north 2 'keys ENTER\nget FORM\nbox FORM\n'
rigAssert "one whose call writes opens its form first, and nothing is made" "$( rigLiveVal FORM dialogTitle north ) $( rigLiveVal FORM dialogControls north ) $( rigLiveCalls '^--part-call' north )" "North is broken field level 0"
rigOpen cold 4 'keys ENTER\nturn\nget PAGE\n'
rigAssert "a tool that could not be read opens nothing" "$( rigLiveCalls '^--part-call' cold ) $( rigLiveVal PAGE dialog cold )" "0 "

echo "-- 5. the panels of the tools --"
rigDrive panels 'keys ENTER\nturn\nrowids KIDS\nselect from-tools\nturn\nwait toolpanels 60\nturn\nshow PAGE\nat @dashboard from-tools\nwaitrows 2 60\nrowids LEVEL\nkeys DOWN\nturn\nshow GAUGE\nkeys ENTER\nturn\nwait list 30\nturn\nget GONE\n'
rigAssert "the Dashboard has the folder" "$( rigIds panels KIDS | grep -c -w from-tools )" "1"
rigAssert "a row for each tool that brings panels" "$( rigIds panels LEVEL )" ".. gauge kiln"
rigHold "the panels stand under the name of their tool, and one that failed says so" panels "Hall gauges" "Gauges open" "Kiln could not be read: its program failed"
rigAssert "Enter goes to the tool" "$( rigLiveVal GONE path panels ) $( rigLiveVal GONE selected panels )" "magic-team/tools gauge"
rigDrive once 'at @dashboard from-tools\nwaitrows 2 60\nat @pending\nturn\nwait list 20\nturn\n'
rigAssert "the panels are read when the folder is shown" "$( rigLiveCalls '^--part-gather dashboard$' once ) $( rigLiveCalls '^--part-gather dashboard$' waits )" "1 0"

echo "-- 6. what the tools know, beside the people and the products --"
rigDrive contacts 'at @contacts\nturn\nwait list 30\nwait toolnodes 60\nturn\nrowids KIDS\nselect from-tools\nturn\nshow ALL\nselect kay\nturn\nshow KAY\nselect lee\nturn\nshow LEE\nat @contacts from-tools\nwaitrows 3 60\nrowids LEVEL\nkeys DOWN\nturn\nshow GAUGE\nkeys ENTER\nget FORM\nkeys ESC\nturn\nkeys DOWN\nturn\nshow DOOR\nkeys ENTER\nturn\nget SHUT\n'
rigAssert "the folder stands in Contacts, a row for each thing a tool knows, and a tool that failed after them" "$( rigIds contacts KIDS | grep -c -w from-tools ) $( rigIds contacts LEVEL )" "1 .. gauge:n door:d kiln:"
rigFrame(){ ## drive, tag, words -- on how many lines of that frame the words stand
	LC_ALL=C grep "^$2|" "$rigTmp/screen-$1.out" | LC_ALL=C grep -c -F -- "$3" || :
}
rigAssert "the folder shows all of it, with what each leads to and which tool could not be read" "$( rigFrame contacts ALL 'Stands in: halls' ) $( rigFrame contacts ALL 'Kept by: kay' ) $( rigFrame contacts ALL 'Kiln could not be read: its program failed' )" "1 1 1"
rigAssert "the page of a contact names what leads to it, with its tool, and nothing else" "$( rigFrame contacts KAY 'Known In The Tools' ) $( rigFrame contacts KAY 'Gauge north' ) $( rigFrame contacts KAY 'Front door' )" "1 1 0"
rigAssert "that of another contact has no such heading" "$( rigFrame contacts LEE 'Lee Guest' | sed 's/^[1-9].*/shown/' ) $( rigFrame contacts LEE 'Known In The Tools' )" "shown 0"
rigAssert "one that names no call shows what it is and opens nothing" "$( rigFrame contacts DOOR 'locked' ) $( rigLiveVal SHUT dialog contacts ) $( rigLiveCalls '^--part-call' contacts )" "1  0"
rigAssert "one that names a call that writes opens its form" "$( rigFrame contacts GAUGE 'Kept by' ) $( rigLiveVal FORM dialogTitle contacts )" "1 Gauge north"
rigDrive products 'at @products\nturn\nwait list 30\nwait toolnodes 60\nselect halls\nturn\nshow WAITS\nwait view 60\nturn\nshow HALLS\nselect roofs\nturn\nwait view 60\nturn\nshow ROOFS\n'
rigAssert "the page of a product names what leads to it, and another has no such heading" "$( rigFrame products HALLS 'Front door' ) $( rigFrame products HALLS 'Its work' ) $( rigFrame products ROOFS 'Its work' ) $( rigFrame products ROOFS 'Known In The Tools' )" "1 1 1 0"
rigAssert "the tools were asked once for all of it" "$( rigLiveCalls '^--part-gather directory$' contacts ) $( rigLiveCalls '^--part-gather directory$' products )" "1 1"

if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ MANAGER SCREEN TOOL PLACES LIVE CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'MANAGER_SCREEN_TOOL_PLACES_LIVE: OK (%d assertions, the real dispatcher)\n' "$rigPassCount"
