#!/usr/bin/env bash
## Behavioural check on the Tools root of the console’s Magic Team block, run rather than read: the parts that the projects of the workspace bring, with a made-up one (manager-screen.tools-part.sh).
## Held: Tools stands after Products; with no part it says so in one sentence; a part has a row by its id, and the left window draws the answer of its first call; inside it stands a row for each described call, a read with nothing to fill in showing its answer and any other what it asks for, then a row for what the part brings to the inbox, the dashboard and the directory;
## each kind of block is drawn, what is hidden stays out, and a block or an answer written wrong says so while the screen goes on; the screen names no part. Each read is the real `--part-list` and `--part-call` of the real dispatcher.
## Enter on a call that writes or takes values opens a dialog of its fields, and what the answer shown offers opens from a list; a value written wrong stays in the dialog, a plan is read and shown before its call can run, a word has to be typed, and the reason of a refusal is shown.
## Held too: options as records, the kinds day, clock, mail, phone and map, a field with a condition, the fields an option brings, and each refusal at the press of the button.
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
rigAssert "Tools stands after Products and before Routines" "$( rigIds none KIDS )" ".. activity launch team teamdata contacts rigclients products outside search tools routines planning schedule"
rigHold "with no part it says so, in one sentence" none "No project of this workspace brings a tool."

echo "-- 2. a part, its first answer and its calls --"
printf 'Name: myx/web-gauge\nDeclares: magic-team:part:gauge:data/portal\n' > "$rigWs/source/myx/web-gauge/project.inf"
printf 'part\tHall gauges\tline\ttier-client\ncall\thome\tread\ttier-client\ncall\tfacts\tread\ttier-client\ncall\tviews\tread\ttier-client\ncall\tlate\tread\ttier-client\ncall\todd\tread\ttier-client\ncall\tset\twrite\ttier-client\nabout\tfacts\tFacts of a gauge\nabout\tviews\tReads as a chart\nabout\tlate\tLate reads\nfield\tlate\tsince\ttext\trequired\t\tSince when\nabout\todd\tAn odd answer\nabout\tset\tSets a gauge\nfield\tset\tlevel\tchoice\trequired\tlow,high\tNew level\nfield\tset\tnote\ttext\toptional\t\tA note\ncall\tfill\twrite\ttier-client\nabout\tfill\tFills a gauge\nfield\tfill\tcount\tnumber\trequired\t\tHow many\nfield\tfill\twhen\tmoment\toptional\t\tFrom when\nfield\tfill\tdays\tseveral\toptional\tmon,tue\tOn days\nfield\tfill\tloud\tflag\toptional\t\tWith a bell\n' > "$rigWs/source/myx/web-gauge/data/portal/part.list"
## the calls with the newer kinds, options as records and conditions, after the others
{
	printf 'call\tbook\twrite\ttier-client\nabout\tbook\tBooks a hall\ncall\tmore\tread\ttier-client\nabout\tmore\tMore of a hall\n'
	printf 'call\twaits\tread\ttier-client\ninbox\twaits\ncall\tday\tread\ttier-client\ndashboard\tday\ncall\tknown\tread\ttier-client\ndirectory\tknown\n'
	printf 'call\toff\twrite\ttier-client\ncall\ton\twrite\ttier-client\ncall\tbare\tread\ttier-client\nabout\tbare\tA bare read\n'
	printf 'field\tbook\troom\tchoice\trequired\t\tRoom\n'
	printf 'option\tbook\troom\t%s\t%s\t%s\t\t%s\n' hall 'Great hall' 'seats forty' '' yard Yard '' '' shed Shed '' 'it is shut' tent Tent '' ''
	printf 'field\tbook\t%s\t%s\t%s\t\t%s\n' cover flag optional 'Under cover' cook text required Cook rain text optional Rain cups number optional Cups weight number optional Weight date day optional 'On day' at clock optional At post mail optional 'Mail to' tel phone optional Phone marks map optional Marks note text optional Note
	printf 'when\tbook\t%s\t%s\t%s\n' cover room hall,yard cook cover true rain cover false
	printf 'trait\tbook\t%s\t%s\t%s\n' cups unit pots cups min 2 cups max 40 cups step 5 weight digits 1 date value 2026-12-31 date hint 'any week' note max 5 note hint 'the words that the keeper of the hall reads out before the doors open to the guests'
} >> "$rigWs/source/myx/web-gauge/data/portal/part.list"
cp "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/manager-screen.tools-part.sh" "$rigWs/source/myx/web-gauge/data/portal/part.sh"
## a limited project, so the owner of the rig approves its files first
printf 'HUMAN_OWNER_CONSOLE_ACCOUNT=%s\n' "$( id -un )" > "$rigWs/.local/.agents/magic-team.agent.env"
rigContacts(){ ## the operation, its words...
	( cd "$rigWs" && env -i HOME="$rigHome" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" MDAT_WORKSPACE_MODE=team-rig MMDAPP="$rigWs" MDLT_ORIGIN="$MDLT_ORIGIN" MDAT_DATA_ROOT="$rigStore" MDAT_SKILLSET_ROOT="$rigHome/skills" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsContacts.fn.sh" "$@" ) 2> "$rigTmp/contacts.err"
}
rigDigest="$( rigContacts --access-projects | LC_ALL=C awk -F '\t' '$1 == "myx/web-gauge" { print $3 ; }' )"
rigContacts --access-project-approve myx/web-gauge "$rigDigest" || rigRefuse "the project could not be approved: $( < "$rigTmp/contacts.err" )"
## the cases below are of an account that nobody is named for
rm -f -- "$rigWs/.local/.agents/magic-team.agent.env"
rigDrive rows 'rowids IDS\nshow LEVEL\nkeys DOWN\nturn\nwait view 20\nturn\nshow PAGE\nkeys ENTER\nturn\nrowids CALLS\n'
rigAssert "a row a part, by its id, after the way up" "$( rigIds rows IDS )" ".. gauge"
rigHold "the row and the table name the part as its project does" rows "Hall gauges"
rigHold "the answer of the first call is drawn: its title, the names of its columns, its cells" rows "Gauges of the hall" "Read at" "Size" "north" "south" "2.0K" "512B"
rigHold "a moment is written in the time of the machine" rows "$( env -u TZ "$rigPython" -c 'import time ; print(time.strftime("%Y-%m-%d %H:%M", time.localtime(1790000000)))' )"
rigAssert "a hidden column stays out" "$( rigLiveHolds rows 'unseen-cell' )" "no"
rigAssert "inside the part a row for each described call, in the order of its list, then what it brings to the lists" "$( rigIds rows CALLS )" ".. facts views late odd set fill book more bare inbox:waits dashboard:day directory:known"
rigAssert "the parts and the first answer were each asked once" "$( rigLiveCalls '^--part-list$' rows ) $( rigLiveCalls '^--part-call gauge home$' rows )" "1 1"

echo "-- 3. the calls inside a part --"
rigCall(){ ## tag, how many rows down the call stands
	rigDrive "$1" "size 220 70\nturn\nkeys DOWN\nturn\nkeys ENTER\nturn\nkeys$( printf ' DOWN%.0s' $( seq 1 "$2" ) )\nturn\nwait view 20\nturn\nshow PAGE\nget PAGE\n"
}
rigCall facts 1
rigHold "a message with its detail, a record by its labels, and figures" facts "The north gauge is old." "It was made long ago." "North" "State" "open" "Load" "1h 1m" "Hall side" "Gauges" "2 of three"
rigAssert "a hidden field stays out" "$( rigLiveHolds facts 'unseen-field' )" "no"
rigHold "a kind the screen does not know shows its text, and a block written wrong says so while the next one stands" facts "A dial reads seven." "This block could not be drawn." "After the broken one."
rigHold "a message with its reason and code, the commands of a block, a link with its address and hint, a value alone, a numbered list, and a value with the address of another field" facts "No oil" "E-7" "Oil it, Forget it" "The shop (https://shop.example/oil)" "Open on weekdays" "1h 1m" "1. Drain it" "2. Fill it" "Acme (https://acme.example)" "From the plate" "S-1"
rigHold "the pages of tabs one below another, one that is read on its own by its name, and the blocks of columns" facts "Wear" "Little worn." "Past" "Left side." "Turn it"
rigCall views 2
rigHold "a chart with its labels, Markdown, an option with its block, and the names of a form and a menu" views "Reads of the days" "1 mon" "0.5" "one" "Read the manual first." "Older reads" "Nothing older." "Set a gauge" "Start again"
rigCall late 3
rigHold "a read that has something to fill in shows what it asks for" late "Late reads" "Since when" "text, required"
rigCall odd 4
rigHold "an answer that is no list of blocks says so" odd "The tool answered in a form the screen does not know."
rigCall set 5
rigHold "a call that writes shows what it asks for" set "Sets a gauge" "New level" "low, high" "A note"
rigAssert "neither the read with a field nor the call that writes was made" "$( rigLiveCalls '^--part-call gauge late' late ) $( rigLiveCalls '^--part-call gauge set' set )" "0 0"

echo "-- 4. forms, as an account that no contact is named for --"
rigAsk(){ ## tag, how many rows down the call stands, the rest of the script
	rigDrive "$1" "keys DOWN\nturn\nkeys ENTER\nturn\nkeys$( printf ' DOWN%.0s' $( seq 1 "$2" ) )\nturn\nwait view 20\nturn\n$3"
}
rigAsk refused 5 'keys ENTER\nget FORM\nbox FORM\nkeys DOWN TAB h i ENTER\nwait action 30\nturn\nshow PAGE\n'
rigAssert "Enter on a call that writes opens a dialog of its fields" "$( rigLiveVal FORM dialogTitle refused )" "Sets a gauge"
rigHold "a choice offers its options, and each field stands by its label" refused "New level" "low" "high" "A note"
rigHold "a write with no contact named says why it was refused" refused "no contact, or more than one"

echo "-- 5. forms, as a contact --"
mkdir -p "$rigStore/contacts/persons"
( set +u ; . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRecord.decl.include" ; AgentsToolsContactsRecordPersonRead none || : ; crId=pat crName="Pat Console" crTier=tier-client crKeywords="login:$( id -un )" ; AgentsToolsContactsRecordPersonText ) > "$rigStore/contacts/persons/pat.md"
rigAsk given 5 'keys ENTER\nkeys DOWN DOWN TAB h i ENTER\nwait action 30\nturn\nshow PAGE\n'
rigHold "the call gets the values of the dialog, and its answer stands in the left window" given "Sets a gauge, answered" "set {level:high,note:hi}"
rigAssert "it was made once, its values on the standard input" "$( rigLiveCalls '^--part-call gauge set --from-stdin$' given )" "1"
rigAsk empty 5 'keys ENTER\nkeys TAB TAB SPACE\nget FORM\n'
rigAssert "a choice that is needed and not made keeps the dialog open, with its name" "$( rigLiveVal FORM dialogSays empty )" "nothing is done: New level is empty"
rigAsk kinds 6 'keys ENTER\nbox FORM\nkeys x ENTER\nget WRONG\nkeys BACKSPACE 7 TAB 2 0 2 6 - 1 2 - 2 8 SPACE 1 0 : 0 0 TAB SPACE TAB SPACE ENTER\nwait action 30\nturn\nshow PAGE\n'
rigAssert "a number written wrong stays in the dialog, with its name" "$( rigLiveVal WRONG dialogSays kinds )" "How many: x is no number"
rigHold "each kind of field gives its own value: a number, a moment in UTC, the options checked and a flag" kinds "fill {count:7,when:$( env -u TZ "$rigPython" -c 'import datetime ; print(datetime.datetime(2026, 12, 28, 10, 0).astimezone(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:00.000Z"))' ),days:[mon],loud:true}"

echo "-- 6. what an answer offers --"
rigDrive row 'keys DOWN\nturn\nwait view 20\nturn\nkeys o\nget OFFER\nkeys ENTER\nwait action 30\nturn\nshow PAGE\n'
rigAssert "an entry of a row is offered by the first cell of its row" "$( rigLiveVal OFFER dialogOptionWords row )" "offer=south: Empty it"
rigHold "an entry that asks nothing runs at once, and its answer stands in place of the one before" row "Empty it, answered" "set {level:low}"
rigAsk plan 2 'keys o\nget OFFER\nkeys DOWN DOWN ENTER\nbox FORM\nkeys y ENTER\nwait action 30\nturn\nbox PLAN\nkeys ENTER\nget WORD\nkeys A G A I N ENTER\nwait action 30\nturn\nshow PAGE\n'
rigAssert "a form and a menu of the answer are offered by their names" "$( rigLiveVal OFFER dialogOptionWords plan )" "offer=Set a gauge,Paint a gauge,Start again,Start wrongly"
rigHold "the dialog of an entry has its text and its fields" plan "Every gauge begins at zero." "Why"
rigHold "its plan is read with its values and those of the form, and shown" plan "late {level:zero,note:y}"
rigAssert "without the word nothing runs" "$( rigLiveVal WORD dialogSays plan )" "nothing is done: the word typed is not AGAIN"
rigHold "with the word the call runs with the values the plan was made of" plan "Start again, answered" "set {level:zero,note:y}"
rigAssert "the plan and the call were each made once" "$( rigLiveCalls '^--part-call gauge late --from-stdin$' plan ) $( rigLiveCalls '^--part-call gauge set --from-stdin$' plan )" "1 1"
rigAsk wrong 2 'keys o\nkeys DOWN DOWN DOWN ENTER\nbox FORM\nkeys ENTER\nwait action 30\nturn\nget PLAN\n'
rigHold "an entry with neither text nor fields says that there is nothing to fill in" wrong "There is nothing to fill in."
rigAssert "a plan that cannot be read says so, and nothing runs" "$( rigLiveVal PLAN dialogTitle wrong ) $( rigLiveCalls '^--part-call gauge set' wrong )" "The plan failed 0"
rigAsk same 2 'keys o\nkeys ENTER\nget FORM\n'
rigAssert "a form without fields of its own takes those its call is described with" "$( rigLiveVal FORM dialogControls same )" "field level,field note"
rigAsk paint 2 'keys o\nkeys DOWN ENTER\nbox FORM\nkeys # 1 2 A TAB BACKSPACE 9 ENTER\nget SHADE\nkeys BACKTAB B 3 4 ENTER\nget SIZE\nkeys TAB BACKSPACE 4 ENTER\nwait action 30\nturn\nshow PAGE\n'
rigHold "a form has its own command, a field that the console has no control for says where it is filled in" paint "Paint a gauge" "Paper" "filled in at the Hub"
rigAssert "a colour written wrong stays in the dialog" "$( rigLiveVal SHADE dialogSays paint )" "Shade: #12A is no colour, as #336699"
rigAssert "a number out of its bounds stays in the dialog" "$( rigLiveVal SIZE dialogSays paint )" "Size: 9 is above 5"
rigHold "the call gets the colour and the number" paint "set {shade:#12ab34,size:4}"
rigAsk bar 1 'get PAGE\nkeys o\nget OFFER\n'
rigAssert "the commands of a block are offered by their names" "$( rigLiveVal OFFER dialogOptionWords bar )" "offer=Oil it,Forget it,Past,Turn it"
rigAsk nothing 4 'get PAGE\nkeys o\nget OFFER\n'
rigAssert "an answer that offers nothing opens no list" "$( rigLiveVal OFFER dialog nothing )" ""

echo "-- 7. options as records, the newer kinds, and conditions --"
rigBig(){ ## tag, how many rows down the call stands, the rest of the script -- on a screen wide and high enough for the long dialogs
	rigAsk "$1" "$2" "size 220 70\nturn\n$3"
}
rigBig bookfocus 7 'show PAGE\n'
rigHold "the window of a call with record options is drawn: their names, a refused one with its reason" bookfocus "Books a hall" "choice, required, Great hall, Yard, Shed (it is shut), Tent"
rigHold "a field with a condition says it, by the label of the other field and the names of its values" bookfocus "when Room is Great hall or Yard" "when Under cover is set" "when Under cover is not set"
rigHold "a number shows its unit and its bounds" bookfocus "number, in pots, min 2, max 40"
rigBig booklook 7 'keys ENTER\nget FORM\nbox FORM\n'
rigHold "an option shows its hint, or its reason, after its name" booklook "Great hall -- seats forty" "Shed (it is shut)"
rigHold "the hints of the kinds, the unit and the words of a condition stand in the labels" booklook "On day, as 2026-12-31 -- any week" "At, as 18:00" "Marks, one name=value a line" "Cups (pots)" "Under cover -- when Room is Great hall or Yard"
rigHold "a note too long for a label stands above its control" booklook "the words that the keeper of the hall reads out"
## room, cover, cook, rain, cups, weight, date, at, post, tel, marks, note
rigBig booksend 7 'keys ENTER\nkeys DOWN TAB SPACE TAB a n n TAB w TAB 7 TAB 1 . 5 TAB TAB 1 8 : 0 0 TAB a @ b TAB + 1 SPACE 2 3 4 TAB a = 1 ENTER b = x TAB h i ENTER\nwait action 30\nturn\nshow PAGE\n'
rigHold "each newer kind goes as its JSON, a map by name, and a field hidden by its condition is not sent though filled" booksend "book {room:hall,cover:true,cook:ann,cups:7,weight:1.5,date:2026-12-31,at:18:00,post:a@b,tel:+1234,marks:{a:1,b:x},note:hi}"
rigBig bookbare 7 'keys ENTER\nkeys DOWN DOWN TAB TAB TAB TAB TAB TAB BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE ENTER\nwait action 30\nturn\nshow PAGE\n'
rigHold "a required field that is hidden is not asked for, an empty field of a kind is null and an empty map has no name" bookbare "book {room:yard,cover:false,rain:,cups:null,weight:null,date:null,at:null,post:null,tel:null,marks:{},note:}"
## the flag stays ticked and the cook typed, but the room hides the flag, and so the cook after it
rigBig bookchain 7 'keys ENTER\nkeys DOWN DOWN DOWN DOWN TAB SPACE TAB a n n ENTER\nwait action 30\nturn\nshow PAGE\n'
rigHold "a chain of two conditions is followed" bookchain "book {room:tent,cups:null,weight:null,date:2026-12-31,at:null,post:null,tel:null,marks:{},note:}"
rigBig bookneed 7 'keys ENTER\nkeys DOWN TAB SPACE ENTER\nget NEED\n'
rigAssert "a required field that is shown is asked for" "$( rigLiveVal NEED dialogSays bookneed ) $( rigLiveCalls '^--part-call gauge book' bookneed )" "nothing is done: Cook is empty 0"
rigBig bookwrong 7 'keys ENTER\nkeys DOWN DOWN DOWN ENTER\nget SHUT\nkeys UP UP TAB TAB TAB TAB 8 ENTER\nget STEP\nkeys BACKSPACE 7 TAB 1 . 2 5 ENTER\nget DIGITS\nkeys BACKSPACE TAB BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE 0 2 - 3 0 ENTER\nget DAY\nkeys BACKSPACE BACKSPACE 2 8 TAB 2 4 : 0 0 ENTER\nget CLOCK\nkeys BACKSPACE BACKSPACE BACKSPACE BACKSPACE BACKSPACE TAB a b ENTER\nget MAIL\nkeys BACKSPACE BACKSPACE TAB 1 2 ENTER\nget PHONE\nkeys BACKSPACE BACKSPACE TAB a TAB ENTER\nget SIGN\nkeys BACKTAB BACKSPACE a = 1 ENTER a = 2 TAB ENTER\nget TWICE\nkeys BACKTAB BACKSPACE BACKSPACE BACKSPACE BACKSPACE TAB h e l l o o ENTER\nget LONG\nkeys BACKSPACE ENTER\nwait action 30\nturn\nshow PAGE\n'
rigWrong(){ ## what is asserted, tag, the sentence
	rigAssert "$1" "$( rigLiveVal "$2" dialog bookwrong | cut -d: -f1 ) $( rigLiveVal "$2" dialogSays bookwrong )" "tool-form $3"
}
rigWrong "a refused option keeps the dialog, with its reason" SHUT "Room: Shed cannot be chosen: it is shut"
rigWrong "a number off its step keeps the dialog" STEP "Cups: 8 is not in steps of 5"
rigWrong "a number with too many digits keeps the dialog" DIGITS "Weight: 1.25 has more digits after the point than 1"
rigWrong "a day that does not exist keeps the dialog" DAY "On day: 2026-02-30 is no day, as 2026-12-31"
rigWrong "a clock time written wrong keeps the dialog" CLOCK "At: 24:00 is no time of day, as 18:00"
rigWrong "a mail written wrong keeps the dialog" MAIL "Mail to: ab is no mail address"
rigWrong "a phone written wrong keeps the dialog" PHONE "Phone: 12 is no phone number"
rigWrong "a map line without = keeps the dialog" SIGN "Marks: a is no name=value"
rigWrong "a name given twice keeps the dialog" TWICE "Marks: a is given twice"
rigWrong "a text longer than its max keeps the dialog" LONG "Note: the text is longer than 5"
rigAssert "nothing was made before each was put right" "$( rigLiveCalls '^--part-call gauge book' bookwrong )" "1"
rigBig morelook 8 'show PAGE\nkeys o\nkeys ENTER\nget FORM\nbox FORM\n'
rigHold "a map reads as its names with their values" morelook "a: 1, b: two"
rigAssert "the fields that options bring stand right after their field, at any depth" "$( rigLiveVal FORM dialogControls morelook )" "field size,field wheels,field brake,field extras,field watts,field marks"
rigHold "each says the option it belongs to" morelook "Wheels -- when Size is Big" "Brake -- when Wheels is Four" "Watts -- when Extras is Lamp"
## size, wheels, brake, extras, watts, marks: the fields of an option not chosen are filled and left
rigBig moresmall 8 'keys o\nkeys ENTER\nkeys DOWN TAB DOWN DOWN TAB x TAB TAB 9 ENTER\nwait action 30\nturn\nshow PAGE\n'
rigHold "the fields of an option not chosen are not sent, not even the value its entry brings, and a map starts as lines" moresmall "set {size:s,extras:[],marks:{a:1,b:two}}"
rigBig morebig 8 'keys o\nkeys ENTER\nkeys DOWN DOWN TAB DOWN DOWN TAB TAB SPACE TAB 9 BACKSPACE BACKSPACE 9 ENTER\nget NEED\nkeys BACKTAB BACKTAB x ENTER\nwait action 30\nturn\nshow PAGE\n'
rigAssert "a required field of a chosen option is asked for" "$( rigLiveVal NEED dialogSays morebig )" "nothing is done: Brake is empty"
## a value the entry brings keeps its place, first
rigHold "the fields of the chosen options are sent, the typed value over the one brought" morebig "set {watts:9,size:b,wheels:four,brake:x,extras:[lamp],marks:{a:1,b:two}}"

echo "-- 8. a call that ends with nothing to show --"
rigBig actoff 8 'keys o\nkeys DOWN ENTER\nwait action 30\nturn\nget DONE\nshow PAGE\n'
rigAssert "an act that answers a line for the log alone says that it is done" "$( rigLiveVal DONE notice actoff ) $( rigLiveCalls '^--part-call gauge off --from-stdin$' actoff )" "Switch off: done 1"
rigHold "and what stood in the left window stays" actoff "a: 1, b: two"
rigBig acton 8 'keys o\nkeys DOWN DOWN ENTER\nwait action 30\nturn\nget DONE\nshow PAGE\n'
rigAssert "so does an act that answers an empty list of blocks" "$( rigLiveVal DONE notice acton ) $( rigLiveHolds acton "a: 1, b: two" )" "Switch on: done yes"
rigCall bare 9
rigHold "a read with nothing to show says so" bare "There is nothing here."

echo "-- 9. what the part brings to the inbox, the dashboard and the directory --"
rigCall waits 10
rigHold "what waits stands with its moment, its note and its words" waits "What waits" "North is broken" "two halls" "It reads nothing." "South is late" "$( env -u TZ "$rigPython" -c 'import time ; print(time.strftime("%Y-%m-%d %H:%M", time.localtime(1790000000)))' )"
rigCall day 11
rigHold "its blocks for the dashboard are drawn" day "Its dashboard" "Gauges open"
rigCall known 12
rigHold "what it knows stands with what each leads to" known "What it knows" "Gauge north" "Kept by: kay, Fed by: mains"
rigAssert "each was asked once" "$( rigLiveCalls '^--part-call gauge waits$' waits ) $( rigLiveCalls '^--part-call gauge day$' day ) $( rigLiveCalls '^--part-call gauge known$' known )" "1 1 1"
rigBig waitopen 10 'keys o\nget OFFER\nkeys ENTER\nwait action 30\nturn\nshow PAGE\n'
rigHold "an entry that names a call is opened by it, with its values" waitopen "set {level:zero}"
rigAssert "and one that names none offers nothing" "$( rigLiveVal OFFER dialogOptions waitopen )" "offer=0"

echo "-- 10. the screen names no part --"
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
