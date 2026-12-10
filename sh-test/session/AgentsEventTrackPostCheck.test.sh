#!/usr/bin/env bash
## Behavioural check on the tooling's tracking posts and the event-track feed that sends them.
## What is held: MAGIC.md, "AgentsEventTrackPostCheck: what it holds". Offline: a fake curl, a rig tree.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || rigRefuse "dispatcher not found: sh-scripts/DistroAgentsTools.fn.sh"
[ -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/event-track.post.format.md ] || rigRefuse "the template is not in the package: sh-lib/*/event-track.post.format.md"
## An unwaited spawn leaves a detached control thread: the rig ends it before removing its tree.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsEventTrackPostCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" || : ; rm -rf -- "$rigTmp"' EXIT

rigPassCount=0
rigFailCount=0
rigAssert(){ ## what is asserted, got, want
	if [ "$2" = "$3" ] ; then
		printf '  PASS  %s\n' "$1" ; rigPassCount=$(( rigPassCount + 1 ))
	else
		printf '  FAIL  %s\n        got:  %s\n        want: %s\n' "$1" "$2" "$3" ; rigFailCount=$(( rigFailCount + 1 ))
	fi
}
rigYes(){ "$@" > /dev/null 2>&1 && printf yes || printf no ; }
rigCount(){ ## file, fixed line -- how many lines are exactly it
	LC_ALL=C grep -c -x -F -- "$2" "$1" 2> /dev/null || :
}
## rigFlat reads a payload as path=value lines, rigBoxes as `BOX <title> | <subtitle>` and its lines.
cat > "$rigTmp/view.awk" <<'RIG_VIEW_EOF'
BEGIN { jfLibrary = 1 ; }
{ docText = docText ( NR > 1 ? "\n" : "" ) $0 ; }
function printBoxHead() { if ( inBox && ! boxHeaded ) { print "BOX " boxTitle ( boxSubtitle != "" ? " | " boxSubtitle : "" ) ; boxHeaded = 1 ; } ; }
END {
	if ( jfWalkText( docText ) != 0 ) { print "NOT-JSON" ; exit 1 ; }
	rootPrefix = ( jfRootChar == "[" ) ? "blocks" : ""
	for ( nodeNo = 1 ; nodeNo <= jfNodeN ; nodeNo++ ) {
		nodePath = rootPrefix jfNodePath[nodeNo] ; nodeType = jfNodeType[nodeNo] ; nodeValue = jfNodeValue[nodeNo]
		if ( viewMode == "flat" ) { gsub( /\n/, "\\n", nodeValue ) ; print nodePath "=" ( nodeType == "{" || nodeType == "[" ? nodeType : "" ) nodeValue ; continue ; }
		if ( nodePath ~ /^blocks\.[0-9]+\.type$/ ) { inBox = ( nodeValue == "container" ) ; boxHeaded = 0 ; boxTitle = "" ; boxSubtitle = "" ; pendingText = "" ; codeStyle = 0 ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.rich_text_title\.elements\.0\.elements\.[0-9]+\.name$/ ) { boxTitle = boxTitle "[" nodeValue "]" ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.rich_text_title\.elements\.0\.elements\.[0-9]+\.text$/ ) { pendingText = nodeValue ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.rich_text_title\.elements\.0\.elements\.[0-9]+\.style\.code$/ ) { codeStyle = 1 ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.rich_text_title\.elements\.0\.elements\.[0-9]+$/ ) { boxTitle = boxTitle ( codeStyle ? "`" pendingText "`" : pendingText ) ; pendingText = "" ; codeStyle = 0 ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.subtitle\.text$/ ) { boxSubtitle = nodeValue ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.child_blocks\.[0-9]+\.text\.text$/ ) { printBoxHead() ; print nodeValue ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.child_blocks\.[0-9]+\.elements\.[0-9]+\.text$/ ) { printBoxHead() ; print "~ " nodeValue ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.text\.text$/ ) { print nodeValue ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.elements\.[0-9]+\.text$/ ) { print "~ " nodeValue ; }
	}
}
RIG_VIEW_EOF
rigFlat(){ LC_ALL=C awk -v viewMode=flat -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsHarnessJsonField.awk -f "$rigTmp/view.awk" < "$1" ; }
rigBoxes(){ LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsHarnessJsonField.awk -f "$rigTmp/view.awk" < "$1" ; }
## A date token as its form alone, <date FORMAT>: the moment of a kind's own line is now.
rigMask(){ LC_ALL=C sed -E 's/<!date\^[0-9]+\^([^|]*)\|[^>]*>/<date \1>/g' ; }
## Counts what the box replaces: loose block, odd child, divider, quote bar, empty line.
rigShape(){
	rigFlat "$1" | LC_ALL=C awk '
		/^blocks\.[0-9]+\.type=/ && $0 !~ /=container$/ { looseCount++ ; }
		/^blocks\.[0-9]+\.child_blocks\.[0-9]+\.type=/ && $0 !~ /=(section|context)$/ { oddCount++ ; }
		/\.type=divider$/ { dividerCount++ ; }
		/\.text=/ {
			nodeText = substr( $0, index( $0, "=" ) + 1 ) ;
			if ( nodeText ~ /^(>|&gt;)/ || nodeText ~ /\\n(>|&gt;)/ ) { quoteCount++ ; } ;
			if ( nodeText == "" || nodeText ~ /^\\n/ || nodeText ~ /\\n\\n/ || nodeText ~ /\\n$/ ) { spacerCount++ ; } ;
		}
		END { print looseCount + 0 ":" oddCount + 0 ":" dividerCount + 0 ":" quoteCount + 0 ":" spacerCount + 0 ; }'
}
## The longest section, context or subtitle text, in UTF-16 characters as Slack counts.
rigTextMax(){ ## blocks or payload file, section|context|subtitle
	rigFlat "$1" | LC_ALL=C awk -v wantKind="$2" '
		( wantKind == "section" && /^blocks\.[0-9]+\.(child_blocks\.[0-9]+\.)?text\.text=/ ) || ( wantKind == "context" && /^blocks\.[0-9]+\.(child_blocks\.[0-9]+\.)?elements\.[0-9]+\.text=/ ) || ( wantKind == "subtitle" && /^blocks\.[0-9]+\.subtitle\.text=/ ) {
			nodeText = substr( $0, index( $0, "=" ) + 1 ) ;
			gsub( /\\n/, "\n", nodeText ) ; gsub( /[\200-\277]/, "", nodeText ) ; astralCount = gsub( /[\360-\367]/, "", nodeText ) ;
			if ( length( nodeText ) + 2 * astralCount > mostLength ) { mostLength = length( nodeText ) + 2 * astralCount ; } ;
		}
		END { print mostLength + 0 ; }'
}

mkdir -p "$rigTmp/skills/magic-tester" "$rigTmp/skills/magic-coordinator"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigTmp/skills/magic-tester/magic-tester.basic.md"

echo "-- every kind renders from the template, as a block of its subject --"
MDSC_CMD=rig
unset MDAT_SKILLSET_ROOT
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackPost.include || rigRefuse "the tracking post's library does not load"
## The render's own workspace, render-ws: its own Slack account cache, and no session directory unless made.
rigRenderSid="abcdef01-2345-4000-8000-000000000001"
printf '%s\n' 'rig-generation' 'human-owner=U0RIGOWNER=owner=Owner=Owner=rig' 'magic-devops=-' | ( rigOwnerWs="$rigTmp/render-ws" rigOwnerIdentityPut ) || rigRefuse "the rig's Slack account cache was not written"
rigRender(){ ## kind, out dir, lines file, name=value... -- each post's files, and beside them <n>: its blocks as rigBoxes reads them
	local renderKind="$1" renderDir="$2" renderFrom="$3" renderRc=0 renderPost
	shift 3
	rm -rf "$renderDir" ; mkdir -p "$renderDir"
	MMDAPP="$rigTmp/render-ws" AgentsEventTrackPostRender "$renderKind" magic-tester "$rigRenderSid" "$renderDir" "$renderFrom" "$@" || renderRc=$?
	for renderPost in "$renderDir"/*.blocks ; do
		[ ! -f "$renderPost" ] || rigBoxes "$renderPost" > "${renderPost%.blocks}"
	done
	return "$renderRc"
}
rigTitle(){ ## blocks or payload file, box number from 0
	rigFlat "$1" | LC_ALL=C awk -v boxStem="blocks.$2.rich_text_title.elements.0.elements." 'index( $0, boxStem ) == 1 && $0 !~ /=[{[][0-9]+$/ { printf "%s|", substr( $0, length( boxStem ) + 1 ) ; }'
}
rigKindsFrom="$( date +%s )"
for rigKindLabel in "start;run;▶️ run start — rig-what" "end;run;🏁 run end · succeeded" "handback;run;📦 handback: none posted" \
	"notice;run;⚠️ notice: rig-what" "refusal;system;🚫 refusal: rig-what" "error;system;⛔ error: rig-what" "activity;system;📋 rig-what" ; do
	rigKind="${rigKindLabel%%;*}" ; rigRest="${rigKindLabel#*;}" ; rigLabel="${rigRest#*;}"
	rigHeader='BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <date {date_short_pretty} at {time}>' ; rigPlainHeader='👤 *magic-tester* (run `abcdef01`)'
	[ "${rigRest%%;*}" != "system" ] || { rigHeader='BOX [gear] system | run `abcdef01` · <date {date_short_pretty} at {time}>' ; rigPlainHeader='⚙️ system · run `abcdef01`' ; }
	rigRender "$rigKind" "$rigTmp/k-$rigKind" /dev/null what=rig-what cli=rig-cli outcome=succeeded handback='none posted' \
		tokens='in=1100 cache-read=200 cache-write=300 out=1400 (incl. 1 sub-session)'
	rigAssert "$rigKind: one post, one box of its subject, its subtitle one date of that subject's form, then its own label" \
		"$( find "$rigTmp/k-$rigKind" -maxdepth 1 -name '*.blocks' | LC_ALL=C grep -c . ):$( LC_ALL=C grep -c '^BOX ' "$rigTmp/k-$rigKind/000001" ):$( LC_ALL=C sed -n 1p "$rigTmp/k-$rigKind/000001" | rigMask ):$( LC_ALL=C sed -n 2p "$rigTmp/k-$rigKind/000001" )" "1:1:$rigHeader:$rigLabel"
	rigAssert "$rigKind: nothing but the box: no block outside one, no odd child, no divider, no quote bar, no empty line" "$( rigShape "$rigTmp/k-$rigKind/000001.blocks" )" 0:0:0:0:0
	rigAssert "$rigKind: its plain-text rendering keeps its subject's header line, then the label" \
		"$( LC_ALL=C sed -n 1p "$rigTmp/k-$rigKind/000001.plain.001" ):$( LC_ALL=C sed -n 2p "$rigTmp/k-$rigKind/000001.plain.001" )" "$rigPlainHeader:$rigLabel"
	rigAssert "$rigKind: no @here, no addressee line, no member-message author line" \
		"$( LC_ALL=C grep -c -e '@here' -e '^→' -e '\*_' "$rigTmp/k-$rigKind/000001" )" 0
done
rigKindsTo="$( date +%s )"
rigAssert "the fields the caller gave fill their slots" "$( rigCount "$rigTmp/k-end/000001" '🤖 rig-cli' )" 1
rigAssert "a given tokens field reads as in, cache and out" "$( rigCount "$rigTmp/k-end/000001" '🪙 in 1.1K · cache 500 · out 1.4K (incl. 1 sub-session)' )" 1
rigAssert "a line whose slots are all empty is left out" "$( LC_ALL=C awk '/ — |ended:|timed out/ { lineCount++ ; } END { print lineCount + 0 ; }' "$rigTmp/k-error/000001" "$rigTmp/k-end/000001" )" 0
rigAssert "an empty field on a kept line is left out, its label with it" "$( rigCount "$rigTmp/k-end/000001" '🏁 run end · succeeded' )" 1
rigAssert "no field anywhere reads as a placeholder" "$( LC_ALL=C awk '/: -$|: - | -$/ { lineCount++ ; } END { print lineCount + 0 ; }' "$rigTmp"/k-*/000001 )" 0
rigAssert "a line whose first field is empty opens with the next one, not its separator" \
	"$( rigRender start "$rigTmp/k-sep" /dev/null runs=native wait=true dispatch=none ; LC_ALL=C awk 'NR == 3 || NR == 4 { printf "%s|", $0 ; }' "$rigTmp/k-sep/000001" )" 'runs: native · wait: true · dispatch: `none`|'
rigAssert "a value given as - is no value" "$( rigRender end "$rigTmp/k-dash" /dev/null outcome=- exit-code=0 ; sed -n 2p "$rigTmp/k-dash/000001" )" '🏁 run end · exit 0'
rigRender start "$rigTmp/k-root" /dev/null cli=claude-native runs=native tier=max started-by=magic-tester session-id=154edb9e joined-session=- parent-spawn-id=- tracking-name=- \
	session-thread=CRIG:1.2 host=rig-host workspace=rig-ws started-at='2030-01-01 00:00 +0000' output-file=rig-ws/session.log receipt=spawn-proxy-rig context=rig-context
rigAssert "a root: the session's block holds its id, who started it and its thread, and the starter's own run block its cli, tier and where it runs; no parent or tracking that only repeats the session, no output, receipt or context" \
	"$( rigMask < "$rigTmp/k-root/000001" | LC_ALL=C tr '\n' '|' )" \
	'BOX [thread] session `154edb9e` | <date {ago}>|🚀 session start — by *magic-tester* · 🧵 `CRIG:1.2`|BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <date {date_short_pretty} at {time}>|▶️ run start|🤖 claude-native · runs: native · tier: max|~ 🖥 rig-host / rig-ws · started: 2030-01-01 00:00 +0000|'
rigAssert "nothing in the session's block is a run's: no cli, tier, host or start time is a line of it" \
	"$( LC_ALL=C awk '/^BOX \[bust_in_silhouette\]/ { exit ; } { print ; }' "$rigTmp/k-root/000001" | LC_ALL=C grep -c -e '🤖' -e 'tier:' -e 'runs:' -e '🖥' -e 'started:' )" 0
rigAssert "the same root as plain text: each line where the template has it, an empty line between its two blocks" \
	"$( LC_ALL=C tr '\n' '|' < "$rigTmp/k-root/000001.plain.001" )" \
	'🧵 session `154edb9e`|🚀 session start — by *magic-tester* · 🧵 `CRIG:1.2`||👤 *magic-tester* (run `abcdef01`)|▶️ run start|🤖 claude-native · runs: native · tier: max|🖥 rig-host / rig-ws · started: 2030-01-01 00:00 +0000'
rigFlat "$rigTmp/k-root/000001.blocks" > "$rigTmp/flat.root"
rigAssert "its short text names both boxes" "$(< "$rigTmp/k-root/000001.text" )" 'session 154edb9e, magic-tester (run abcdef01) · 4 lines'
rigAssert "a root whose session thread is given as a link shows the link, and no id" \
	"$( rigRender start "$rigTmp/k-link" /dev/null started-by=magic-tester session-id=154edb9e session-thread=- session-thread-link=https://rig.slack.com/archives/CRIG/p12 ; sed -n 2p "$rigTmp/k-link/000001" )" \
	'🚀 session start — by *magic-tester* · <https://rig.slack.com/archives/CRIG/p12|🧵 thread>'
rigAssert "a start whose member is set up elsewhere and which is paid from elsewhere says both workspaces, after where it runs" \
	"$( rigRender start "$rigTmp/k-ws-both" /dev/null cli=rig-cli host=rig-host workspace=rig-ws member-workspace=rig-ws-member paying-workspace=rig-ws-paying ; LC_ALL=C awk '/^~ / { printf "%s|", $0 ; }' "$rigTmp/k-ws-both/000001" )" \
	"~ 🖥 rig-host / rig-ws · member's: rig-ws-member · paying: rig-ws-paying|"
rigAssert "the same as plain text: one line" \
	"$( LC_ALL=C awk '/^🖥 / { printf "%s|", $0 ; }' "$rigTmp/k-ws-both/000001.plain.001" )" \
	"🖥 rig-host / rig-ws · member's: rig-ws-member · paying: rig-ws-paying|"
rigAssert "one given as - is not shown, its label with it" \
	"$( rigRender start "$rigTmp/k-ws-paying" /dev/null cli=rig-cli host=rig-host workspace=rig-ws member-workspace=- paying-workspace=rig-ws-paying ; LC_ALL=C awk '/^🖥 / { printf "%s|", $0 ; }' "$rigTmp/k-ws-paying/000001.plain.001" )" \
	"🖥 rig-host / rig-ws · paying: rig-ws-paying|"
rigAssert "both given as -, the three being one: the run says its workspace once, and no line of theirs is left" \
	"$( rigRender start "$rigTmp/k-ws-one" /dev/null cli=rig-cli host=rig-host workspace=rig-ws member-workspace=- paying-workspace=- ; LC_ALL=C awk '/^🖥 / { printf "%s|", $0 ; }' "$rigTmp/k-ws-one/000001.plain.001" )" \
	"🖥 rig-host / rig-ws|"
rigRender start "$rigTmp/k-join" /dev/null cli=grok runs=harness tier=fast started-by=- session-id=- session-thread=- joined-session=154edb9e parent-spawn-id=3f2488f9 tracking-name=rig-track
rigAssert "one that joins posts its run block alone: no session block, the session it joined, its own cli and tier" \
	"$( rigMask < "$rigTmp/k-join/000001" | LC_ALL=C tr '\n' '|' )" \
	'BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <date {date_short_pretty} at {time}>|▶️ run start · joined `154edb9e`|🤖 grok · runs: harness · tier: fast|~ parent: `3f2488f9` · tracking: `rig-track`|'
rigAssert "a parent or tracking name that differs from the session is kept" \
	"$( LC_ALL=C sed -n 4p "$rigTmp/k-join/000001" )" '~ parent: `3f2488f9` · tracking: `rig-track`'
printf '%s\n' '2030-01-01T00:09:00Z TOOL Read path=/x/only.md -> ok 10B/1L 1ms' > "$rigTmp/lines.nowhat"
rigRender activity "$rigTmp/k-nowhat" "$rigTmp/lines.nowhat"
rigAssert "no box without a line in it: the activity block, its line left out, has none" \
	"$( LC_ALL=C tr '\n' '|' < "$rigTmp/k-nowhat/000001" )" 'BOX [bust_in_silhouette] magic-tester | <!date^1893456540^{date_short_pretty} at {time}|2030-01-01 00:09 UTC>|📖 Read `x/only.md` → 10 B|'
for rigGone in state review dismissed nonesuch ; do
	rigNoneRc=0 ; rigRender "$rigGone" "$rigTmp/k-$rigGone" /dev/null || rigNoneRc=$?
	rigAssert "a kind the template has no block for renders nothing: $rigGone" "$rigNoneRc:$( find "$rigTmp/k-$rigGone" -maxdepth 1 -name '*.blocks' | LC_ALL=C grep -c . )" 3:0
done
mkdir -p "$rigTmp/k-nosession"
AgentsEventTrackPostRender error magic-tester "" "$rigTmp/k-nosession" /dev/null what=x
rigAssert "no session: the system box's subtitle is its date alone, and its plain-text header leaves the session out" \
	"$( rigBoxes "$rigTmp/k-nosession/000001.blocks" | LC_ALL=C sed -n 1p | rigMask ):$( LC_ALL=C head -1 "$rigTmp/k-nosession/000001.plain.001" )" 'BOX [gear] system | <date {date_short_pretty} at {time}>:⚙️ system'

echo "-- a box is the approved structure: a full-width container, a rich_text title, one date under it --"
rigFlat "$rigTmp/k-start/000001.blocks" > "$rigTmp/flat.start"
rigFlat "$rigTmp/k-error/000001.blocks" > "$rigTmp/flat.error"
rigFlat "$rigTmp/k-nowhat/000001.blocks" > "$rigTmp/flat.member"
rigAssert "a box is a container block of full width, its title rich_text, its subtitle mrkdwn" \
	"$( LC_ALL=C grep -c -x -F -e 'blocks.0.type=container' -e 'blocks.0.width=full' -e 'blocks.0.rich_text_title.type=rich_text' -e 'blocks.0.rich_text_title.elements.0.type=rich_text_section' -e 'blocks.0.subtitle.type=mrkdwn' "$rigTmp/flat.start" )" 5
rigAssert "a session box's title: the thread emoji as an emoji element, ' session ', then the short session id in code style" \
	"$( rigTitle "$rigTmp/k-root/000001.blocks" 0 )" '0.type=emoji|0.name=thread|1.type=text|1.text= session |2.type=text|2.text=154edb9e|2.style.code=true|'
rigAssert "a run box's title: the bust emoji as an emoji element, the member, then its own id in code style" \
	"$( rigTitle "$rigTmp/k-start/000001.blocks" 0 )" '0.type=emoji|0.name=bust_in_silhouette|1.type=text|1.text= magic-tester (run |2.type=text|2.text=abcdef01|2.style.code=true|3.type=text|3.text=)|'
rigAssert "a system box's title: the gear emoji as an emoji element, then ' system'" \
	"$( rigTitle "$rigTmp/k-error/000001.blocks" 0 )" '0.type=emoji|0.name=gear|1.type=text|1.text= system|'
rigAssert "a member box's title: the bust emoji as an emoji element, then the member's name" \
	"$( rigTitle "$rigTmp/k-nowhat/000001.blocks" 0 )" '0.type=emoji|0.name=bust_in_silhouette|1.type=text|1.text= magic-tester|'
rigAssert "no title's text holds a Unicode emoji: it would show as its name" \
	"$( LC_ALL=C awk '/\.rich_text_title\..*\.text=/ && /[^ -~]/ { lineCount++ ; } END { print lineCount + 0 ; }' "$rigTmp/flat.start" "$rigTmp/flat.root" "$rigTmp/flat.error" "$rigTmp/flat.member" )" 0
rigAssert "a session box's subtitle: when, one date as {ago}, its fallback the UTC date and time, and no member" \
	"$( LC_ALL=C grep -c -E '^blocks\.0\.subtitle\.text=<!date\^[0-9]+\^\{ago\}\|[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2} UTC>$' "$rigTmp/flat.root" )" 1
rigAssert "a run box's subtitle: one date as {date_short_pretty} at {time}" \
	"$( LC_ALL=C grep -c -E '^blocks\.0\.subtitle\.text=<!date\^[0-9]+\^\{date_short_pretty\} at \{time\}\|[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2} UTC>$' "$rigTmp/flat.start" )" 1
rigAssert "a system box's subtitle: the run it is about beside it, then one date as {date_short_pretty} at {time}" \
	"$( LC_ALL=C grep -c -E '^blocks\.0\.subtitle\.text=run `abcdef01` · <!date\^[0-9]+\^\{date_short_pretty\} at \{time\}\|[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2} UTC>$' "$rigTmp/flat.error" )" 1
rigAssert "a member box's subtitle: one date as {date_short_pretty} at {time}, the time of its first line" \
	"$( LC_ALL=C sed -n 's/^blocks\.0\.subtitle\.text=//p' "$rigTmp/flat.member" )" '<!date^1893456540^{date_short_pretty} at {time}|2030-01-01 00:09 UTC>'
rigAssert "one date in a subtitle, never a range" \
	"$( LC_ALL=C awk '/^blocks\.0\.subtitle\.text=/ { printf "%d ", gsub( /<!date/, "&" ) ; }' "$rigTmp/flat.start" "$rigTmp/flat.error" "$rigTmp/flat.member" )" '1 1 1 '
rigKindAt="$( LC_ALL=C sed -n 's/^blocks\.0\.subtitle\.text=.*<!date^\([0-9]*\)^.*/\1/p' "$rigTmp/flat.start" )"
rigAssert "a kind's own line is of the moment the post is made: that is its box's date" \
	"$( [ -n "$rigKindAt" ] && [ "$rigKindAt" -ge "$rigKindsFrom" ] && [ "$rigKindAt" -le "$rigKindsTo" ] && printf now || printf 'not now: %s' "$rigKindAt" )" now
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SlackDate.include || rigRefuse "the Slack date helper does not load"
rigAssert "the date is the shared helper's: its moment and its UTC fallback, in the subject's own format" \
	"$( LC_ALL=C sed -n '/^blocks\.0\.subtitle\.text=/ { s/// ; s/\^{[^|]*|/^|/ ; p ; }' "$rigTmp/flat.member" )" "$( AgentsToolsSlackDateToken 1893456540 date-time | LC_ALL=C sed 's/\^{[^|]*|/^|/' )"
rigAssert "both date formats are the template's own lines, to change there" \
	"$( LC_ALL=C grep -c -x -F -e '{{date-format}}{date_short_pretty} at {time}' -e '{{date-format}}{ago}' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/event-track.post.format.md )" 4
printf '%s\n' 'housekeeping: a line with no time' > "$rigTmp/lines.notime"
rigRender feed "$rigTmp/k-notime" "$rigTmp/lines.notime"
rigAssert "no date, no subtitle: a box whose first line has no time has none" \
	"$( LC_ALL=C tr '\n' '|' < "$rigTmp/k-notime/000001" ):$( rigFlat "$rigTmp/k-notime/000001.blocks" | LC_ALL=C grep -c 'subtitle' )" 'BOX [gear] system|• housekeeping: a line with no time|:0'
rigLongName="$( LC_ALL=C awk 'BEGIN { for ( partNo = 1 ; partNo <= 14 ; partNo++ ) { printf "long-name-" ; } ; }' )"
mkdir -p "$rigTmp/k-longname"
AgentsEventTrackPostRender notice "$rigLongName" "$rigRenderSid" "$rigTmp/k-longname" /dev/null what=x
rigAssert "a subtitle is at most 150 characters, never cut inside its date: a name however long is its box's title, its subtitle the date" \
	"$( rigBoxes "$rigTmp/k-longname/000001.blocks" | LC_ALL=C sed -n 1p | rigMask ):$( [ "$( rigTextMax "$rigTmp/k-longname/000001.blocks" subtitle )" -le 150 ] && printf within || printf over )" "BOX [bust_in_silhouette] $rigLongName (run \`abcdef01\`) | <date {date_short_pretty} at {time}>:within"

echo "-- a kind's secondary details are its box's context: small grey text under its lines --"
rigRender refusal "$rigTmp/k-ctx" /dev/null what='Permission refused' tool=Write target=/x/README.md reason='not in the write-root set' \
	refusal-id=refusal-rig-1 dispatch=rig-item entry=rig-entry host=rig-host workspace=rig-ws
rigAssert "the lines in one section, then one context child holding one mrkdwn text" \
	"$( rigFlat "$rigTmp/k-ctx/000001.blocks" | LC_ALL=C grep -E -e '^blocks\.0\.child_blocks(\.[0-9]+(\.text|\.elements\.0)?\.type)?=' | LC_ALL=C tr '\n' '|' )" \
	'blocks.0.child_blocks.0.type=section|blocks.0.child_blocks.0.text.type=mrkdwn|blocks.0.child_blocks.1.type=context|blocks.0.child_blocks.1.elements.0.type=mrkdwn|blocks.0.child_blocks=[2|'
rigAssert "a refusal: the label, the call and the reason are its lines; the refusal id, the item and where are its context" \
	"$( rigMask < "$rigTmp/k-ctx/000001" | LC_ALL=C tr '\n' '|' )" \
	'BOX [gear] system | run `abcdef01` · <date {date_short_pretty} at {time}>|🚫 refusal: Permission refused · `Write` → `/x/README.md`|reason: not in the write-root set|~ refusal-id: `refusal-rig-1` · dispatch: `rig-item` · entry: `rig-entry` · 🖥 rig-host / rig-ws|'
rigAssert "as plain text a context line is a line like any other, where the template has it" \
	"$( LC_ALL=C tr '\n' '|' < "$rigTmp/k-ctx/000001.plain.001" )" \
	'⚙️ system · run `abcdef01`|🚫 refusal: Permission refused · `Write` → `/x/README.md`|reason: not in the write-root set|refusal-id: `refusal-rig-1` · dispatch: `rig-item` · entry: `rig-entry` · 🖥 rig-host / rig-ws'

echo "-- a refusal, a grant and a denial each name every member involved that they have --"
rigRender refusal "$rigTmp/k-who-refusal" /dev/null what='Permission refused' tool=Write target=/x/README.md caller=magic-tester \
	reason='not in the write-root set' refusal-id=refusal-rig-1
rigAssert "a refusal: the member whose call it was, the one party its record holds" \
	"$( rigMask < "$rigTmp/k-who-refusal/000001" | LC_ALL=C tr '\n' '|' )" \
	'BOX [gear] system | run `abcdef01` · <date {date_short_pretty} at {time}>|🚫 refusal: Permission refused · `Write` → `/x/README.md` · 👤 magic-tester|reason: not in the write-root set|~ refusal-id: `refusal-rig-1`|'
rigRender refusal "$rigTmp/k-who-refusal-none" /dev/null what='Permission refused' tool=Write target=/x/README.md caller=- reason=r
rigAssert "a refusal given no member leaves that field out" \
	"$( rigMask < "$rigTmp/k-who-refusal-none/000001" | LC_ALL=C tr '\n' '|' )" \
	'BOX [gear] system | run `abcdef01` · <date {date_short_pretty} at {time}>|🚫 refusal: Permission refused · `Write` → `/x/README.md`|reason: r|'
rigRender grant "$rigTmp/k-who-grant" /dev/null tool=Write target=/x/README.md by=human-owner caller=magic-tester asked=magic-coordinator scope='this session' \
	refusal-id=refusal-rig-1 host=rig-host workspace=rig-ws
rigAssert "a grant: the call, who granted it, whose call it was, who was asked, its scope; the refusal it answers and where are its context" \
	"$( rigMask < "$rigTmp/k-who-grant/000001" | LC_ALL=C tr '\n' '|' )" \
	'BOX [gear] system | run `abcdef01` · <date {date_short_pretty} at {time}>|✅ permission granted · `Write` → `/x/README.md`|granted by: human-owner · 👤 magic-tester · asked: magic-coordinator · scope: this session|~ refusal-id: `refusal-rig-1` · 🖥 rig-host / rig-ws|'
rigRender grant "$rigTmp/k-who-grant-few" /dev/null tool=Write target=/x/README.md by=human-owner caller=magic-tester asked=- scope=once refusal-id=refusal-rig-1
rigAssert "a grant answered by the one who was asked names nobody twice" \
	"$( rigMask < "$rigTmp/k-who-grant-few/000001" | LC_ALL=C tr '\n' '|' )" \
	'BOX [gear] system | run `abcdef01` · <date {date_short_pretty} at {time}>|✅ permission granted · `Write` → `/x/README.md`|granted by: human-owner · 👤 magic-tester · scope: once|~ refusal-id: `refusal-rig-1`|'
rigRender denial "$rigTmp/k-who-denial" /dev/null tool=Write target=/x/README.md by=magic-coordinator caller=magic-tester asked=- scope=- refusal-id=refusal-rig-1 host=rig-host workspace=rig-ws
rigAssert "a denial: the same fields, and never a scope" \
	"$( rigMask < "$rigTmp/k-who-denial/000001" | LC_ALL=C tr '\n' '|' )" \
	'BOX [gear] system | run `abcdef01` · <date {date_short_pretty} at {time}>|❌ permission denied · `Write` → `/x/README.md`|denied by: magic-coordinator · 👤 magic-tester|~ refusal-id: `refusal-rig-1` · 🖥 rig-host / rig-ws|'
rigRender end "$rigTmp/k-ctx-end" /dev/null outcome=succeeded cli=rig-cli armed=no ended-at='<!date^1893456000^{date_num} {time}|2030-01-01 00:00 UTC>'
rigAssert "an end: when it ended is its context, and a date token a caller gives stays one there, unescaped" \
	"$( LC_ALL=C awk 'NR >= 2 { printf "%s|", $0 ; }' "$rigTmp/k-ctx-end/000001" ):$( LC_ALL=C grep -c -e '&lt;!date' "$rigTmp/k-ctx-end/000001" )" \
	'🏁 run end · succeeded|🤖 rig-cli · armed: no|~ ended: <!date^1893456000^{date_num} {time}|2030-01-01 00:00 UTC>|:0'
rigRender error "$rigTmp/k-ctx-error" /dev/null what=rig-what detail=rig-detail host=rig-host at=rig-at
rigAssert "an error: where and when are its context" "$( LC_ALL=C awk 'NR >= 2 { printf "%s|", $0 ; }' "$rigTmp/k-ctx-error/000001" )" '⛔ error: rig-what — rig-detail|~ 🖥 rig-host · at: rig-at|'
rigAssert "a kind with no secondary detail given has no context child" "$( rigFlat "$rigTmp/k-handback/000001.blocks" | LC_ALL=C grep -c -e '=context$' )" 0

echo "-- every post carries a short text beside its boxes --"
rigAssert "the boxes' titles as plain text, then how many lines" \
	"$(< "$rigTmp/k-start/000001.text" ):$(< "$rigTmp/k-handback/000001.text" ):$(< "$rigTmp/k-ctx/000001.text" ):$(< "$rigTmp/k-nowhat/000001.text" )" \
	'magic-tester (run abcdef01) · 2 lines:magic-tester (run abcdef01) · 1 line:system · 3 lines:magic-tester · 1 line'
rigAssert "the template's own line, to change there" "$( LC_ALL=C grep -c -x -F -e '[[{{subjects}}]][[ · {{line-count}}]]' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/event-track.post.format.md )" 1

echo "-- every operation renders as one line by its own template --"
cat > "$rigTmp/ops" <<'RIG_OPS_EOF'
2030-01-01T00:01:00Z TOOL Read path=/w/source/myx/magic-team.armed.md offset=1 limit=200 -> ok 20480B/202L 12ms
2030-01-01T00:01:01Z TOOL Grep pattern=review-by path=/w/myx.distro-agents/sh-lib mode=content -> ok 2100B/31L 40ms
2030-01-01T00:01:02Z TOOL Glob pattern=**/*.routine.md -> ok 3000B/42L 8ms
2030-01-01T00:01:03Z TOOL Edit path=/w/sh-lib/member/AgentsTools.Member.include -> ok 40B/1L 10ms
2030-01-01T00:01:04Z TOOL mcp__myx_distro__Write path=/w/lib.tukaani-xz-java/README.md -> ok 86B/1L 551ms
2030-01-01T00:01:05Z TOOL execute cmd="bash -n sh-lib/member/AgentsTools.Member.include" -> ok 3B/1L 1.2s | "Syntax check"
2030-01-01T00:01:05Z TOOL Bash cmd="ls -la" -> ok 300B/9L 40ms | "Syntax check"
2030-01-01T00:01:06Z TOOL Skill name=magic-team file=magic-team.armed.md section="Nothing stops" -> ok 1965B/19L 725ms
2030-01-01T00:01:07Z TOOL SendMessage to=magic-coordinator -> ok 120B/2L 300ms
2030-01-01T00:01:07Z MSG-OUT to=magic-coordinator
> Done with the README pass, 2 files changed.
> Details follow.
2030-01-01T00:01:07Z MSG-OUT tool=ReportFindings to=magic-coordinator
> {"to":"magic-coordinator","subject":"Two READMEs","findings":"secret-ish body text"}
2030-01-01T00:01:07Z TOOL ReportFindings to=magic-coordinator subject="Two READMEs" -> ok 50B/1L 200ms
2030-01-01T00:01:08Z TOOL Wait sources=slack:C1:1.2 -> ok 1298B/18L 1m05s
2030-01-01T00:01:08Z WAIT-RESULT
> WAIT-RESULT: RECEIVED
> # arrived on: slack:C1:1.2
> 1791464258.897149 | U0RIGUSER | yes, go ahead
2030-01-01T00:01:09Z TOOL Wait mode=continue -> ok 60B/1L 28m20s
2030-01-01T00:01:09Z WAIT-RESULT
> WAIT-RESULT: TIMEOUT (1700s) NEXT: Wait mode=continue
2030-01-01T00:01:10Z SPAWN agent=keeper-myx
> RECEIPT_ID=r1
> SESSION_ID=7f12abcd-0000-4000-8000-000000000009
> STATUS=started
2030-01-01T00:01:10Z TOOL Agent agent=keeper-myx -> ok 200B/5L 3.0s
2030-01-01T00:01:11Z TOOL AskUserQuestion to=human-owner kind=permission -> ok 805B/14L 1m35s
2030-01-01T00:01:11Z ASK to=human-owner kind=permission
> May I write MAGIC.md in lib.tukaani-xz-java?
2030-01-01T00:01:11Z ANSWER
> VERDICT: YES
2030-01-01T00:01:11Z TOOL mcp__myx_distro__EscalateDecision to=human-owner -> ok 640B/12L 2m10s
2030-01-01T00:01:11Z ASK to=human-owner kind=decision
> Which README goes first?
2030-01-01T00:01:11Z ANSWER
> VERDICT: alpha
2030-01-01T00:01:11Z TOOL mcp__myx_distro__ProposeApprove to=human-owner -> ok 700B/12L 3m05s
2030-01-01T00:01:11Z ASK to=human-owner kind=proposal
> Do we retire the old sync?
2030-01-01T00:01:11Z ANSWER
> VERDICT: approved
2030-01-01T00:01:12Z ROUND n=12 in=48000 cache-read=300000 cache-write=10000 out=1200
> Checking the template next.
2030-01-01T00:01:13Z TOOL WebFetch url=https://example.invalid/page -> ok 10B/1L 1.0s
2030-01-01T00:01:14Z NOTE by=magic-tester at=00:01
> a note to the transcript
2030-01-01T00:01:15Z REVIEW item=dispatch-20301001T0000Z-rig kind=handback by=magic-tester text="handback: done (item in running)"
2030-01-01T00:01:16Z VERDICT item=dispatch-20301001T0000Z-rig kind=verdict by=magic-coordinator text="accepted: fine"
2030-01-01T00:01:17Z FINAL
> All done here.
2030-01-01T00:01:18Z RESULT outcome=ok turns=7 in=1100 cache-read=200 cache-write=300 out=1400
> the result text
2030-01-01T00:01:19Z WIDGET colour=blue text="something new"
housekeeping: dispatch-x.md review-by -> magic-coordinator
2030-01-01T00:02:00Z TOOL Read path=/x/a.txt -> error "ERROR: no such file: /x/a.txt" 30B/1L 2ms
> ERROR: no such file: /x/a.txt
2030-01-01T00:02:01Z TOOL execute cmd="false" -> error "[exit code: 1]" 14B/1L 20ms
2030-01-01T00:02:02Z TOOL Write path=/x/README.md -> refused "ERROR: path not in the allowed write-root set" 548B/3L 6.8s
2030-01-01T00:02:03Z TOOL SubagentHandback to=magic-coordinator -> ok 9958B/19L 2.4s
2030-01-01T00:02:03Z HANDBACK to=magic-coordinator
> task: the README pass
> outcome: two files written, one refused
> findings: none
2030-01-01T00:02:04Z TOOL Wait -> ok 887B/13L 12.8s
2030-01-01T00:02:04Z DISMISSED
> WAIT-RESULT: DISMISSED
> WAIT-DISMISSED-BY: C1:1791464999.000100
2030-01-01T00:02:05Z ENDING item=dispatch-x kind=dismissed by=magic-coordinator text="shutdown: done"
2030-01-01T00:02:06Z MODEL model=claude-opus-5-5 service=claude-native cli_session=cli-1
2030-01-01T00:02:07Z RESTART n=1 summary=10240B
2030-01-01T00:02:08Z START session=abcdef01-2345 member=magic-tester item=dispatch-x.md
2030-01-01T00:02:09Z ERROR source=provider kind=overloaded_error
> Overloaded, try again
2030-01-01T00:02:10Z RESULT outcome=error turns=3 in=1 cache-read=0 cache-write=0 out=0
> The run ended on an error
2030-01-01T00:02:11Z END outcome=succeeded exit=0 tokens="in=1100 cache-read=200 cache-write=300 out=1400"
RIG_OPS_EOF
rigRender feed "$rigTmp/k-ops" "$rigTmp/ops"
rigAssert "the operations make one post" "$( find "$rigTmp/k-ops" -maxdepth 1 -name '*.blocks' | LC_ALL=C grep -c . )" 1
## Each wanted line and how often the post holds it, from one pass: the post first, then the list.
LC_ALL=C awk 'FILENAME != "-" { seenCount[$0]++ ; next ; } $0 != "" { print seenCount[$0] + 0 "\t" $0 ; }' "$rigTmp/k-ops/000001" - > "$rigTmp/want.ops" <<'RIG_WANT_EOF' || rigRefuse "the ops post could not be read"
📖 Read `magic-team.armed.md` · lines 1–200 → 20 KB
🔍 Grep `review-by` in `myx.distro-agents/sh-lib` → 31 lines
📁 Glob `**/*.routine.md` → 42 entries
✏️ Edit `AgentsTools.Member.include` → ok
📝 Write `lib.tukaani-xz-java/README.md` → ok
💻 Syntax check — execute `bash -n sh-lib/member/AgentsTools.Member.include` → exit 0 · 1.2 s
💻 Bash `ls -la` → exit 0 · 40 ms
📚 Skill `magic-team` · `magic-team.armed.md` § Nothing stops → 1.9 KB
✉️ SendMessage → *magic-coordinator*: "Done with the README pass, 2 files changed."
📊 ReportFindings → *magic-coordinator*: "Two READMEs"
⏳ Wait → RECEIVED from *U0RIGUSER*: "yes, go ahead" · on: reply · 1 m 5 s
⏳ Wait → TIMEOUT 1700 s · 28 m 20 s
🚀 Agent spawn → *keeper-myx* (session 7f12abcd…) · started
❓ RequestPermission → *human-owner* · permission: "May I write MAGIC.md in lib.tukaani-xz-java?"
❓ EscalateDecision → *human-owner* · decision: "Which README goes first?"
❓ ProposeApprove → *human-owner* · proposal: "Do we retire the old sync?"
🧠 round 12 · in 48K · cache 310K · out 1.2K
🌐 WebFetch `https://example.invalid/page` → 10 B
🗒️ note by *magic-tester*: "a note to the transcript"
🧾 review `dispatch-20301001T0000Z-rig` · handback by *magic-tester*: handback: done (item in running)
⚖️ verdict on `dispatch-20301001T0000Z-rig` by *magic-coordinator*: accepted: fine
💬 final answer: "All done here."
🧠 run ok · 7 turns · in 1.1K · cache 500 · out 1.4K
🔹 widget: something new
• housekeeping: dispatch-x.md review-by -&gt; magic-coordinator
⛔ Read `x/a.txt` → error: ERROR: no such file: /x/a.txt
⛔ execute `false` → error: [exit code: 1]
🚫 Write `x/README.md` → refused: ERROR: path not in the allowed write-root set
📦 handback → *magic-coordinator*: "two files written, one refused"
⏳ Wait → DISMISSED by *C1:1791464999.000100* · 12.8 s
🛑 dismissed `dispatch-x` by *magic-coordinator*: shutdown: done
🤖 model `claude-opus-5-5` · claude-native
♻️ restart 1 · summary 10 KB
▶️ run start · `dispatch-x.md`
⛔ error · provider · overloaded_error: Overloaded, try again
⛔ error · result: The run ended on an error
🏁 run end · succeeded · exit 0 · in 1.1K · cache 500 · out 1.4K
RIG_WANT_EOF
rigOpsCount=0
while IFS=$'\t' read -r rigSeen rigWant ; do
	rigOpsCount=$(( rigOpsCount + 1 ))
	rigAssert "renders: $rigWant" "$rigSeen" 1
done < "$rigTmp/want.ops"
rigAssert "one line per operation, a call and its message events one line, nothing else: no empty line either" \
	"$( LC_ALL=C grep -c -v -e '^BOX ' "$rigTmp/k-ops/000001" )" "$rigOpsCount"
rigAssert "a comment shows once, not again on the next line that has the same" "$( LC_ALL=C grep -c -F 'Syntax check' "$rigTmp/k-ops/000001" )" 1
rigAssert "one box per run of a subject: a new one each time the subject changes, a run of the same subject in one, the immediate operations too" \
	"$( LC_ALL=C awk '/^BOX / { printf "%s ", $2 ; }' "$rigTmp/k-ops/000001" ):$( rigFlat "$rigTmp/k-ops/000001.blocks" | LC_ALL=C grep -c -x -E 'blocks\.[0-9]+\.type=container' )" \
	"[bust_in_silhouette] [bust_in_silhouette] [bust_in_silhouette] [gear] [bust_in_silhouette] [bust_in_silhouette] [bust_in_silhouette] [bust_in_silhouette] :8"
rigAssert "the boxes about the member's run and the boxes of its own lines alternate: run boxes are the 2nd, 6th and 8th" \
	"$( LC_ALL=C awk '/^BOX / { printf "%s", ( index( $0, "(run " ) > 0 ? "R" : ( $2 == "[gear]" ? "S" : "M" ) ) ; } END { print "" ; }' "$rigTmp/k-ops/000001" )" "MRMSMRMR"
rigAssert "a member box names the member; its subtitle is one date, the time of its first line, never a span" \
	"$( LC_ALL=C sed -n 1p "$rigTmp/k-ops/000001" )" 'BOX [bust_in_silhouette] magic-tester | <!date^1893456060^{date_short_pretty} at {time}|2030-01-01 00:01 UTC>'
rigAssert "a run box names the member and its run; its subtitle is one date" \
	"$( rigCount "$rigTmp/k-ops/000001" 'BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <!date^1893456075^{date_short_pretty} at {time}|2030-01-01 00:01 UTC>' )" 1
rigAssert "the handback, both dismissals, the model, the restart and the start, in a row, share one run box, its date their first's" \
	"$( rigCount "$rigTmp/k-ops/000001" 'BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <!date^1893456123^{date_short_pretty} at {time}|2030-01-01 00:02 UTC>' ):$( LC_ALL=C awk '/^BOX / { boxOn = ( index( $0, "^1893456123^" ) > 0 ) ; next ; } boxOn { lineCount++ ; } END { print lineCount + 0 ; }' "$rigTmp/k-ops/000001" )" 1:6
rigAssert "the box sets a block apart: no block outside one, no odd child, no divider, no quote bar, no empty line" "$( rigShape "$rigTmp/k-ops/000001.blocks" )" 0:0:0:0:0
rigAssert "each box's lines are one section, a line break between them" \
	"$( rigFlat "$rigTmp/k-ops/000001.blocks" | rigNeedle='blocks.0.child_blocks.0.text.text=📖 Read `magic-team.armed.md` · lines 1–200 → 20 KB\n🔍 Grep `review-by` in `myx.distro-agents/sh-lib` → 31 lines\n' LC_ALL=C awk '/^blocks\.[0-9]+\.child_blocks=\[1$/ { sectionCount++ ; } index( $0, ENVIRON["rigNeedle"] ) { needleCount++ ; } END { print sectionCount + 0 ":" needleCount + 0 ; }' )" 8:1
## A post's plain-text rendering. Empty lines, then misplaced lines: a header after a non-empty line, or anything but a header after an empty one.
rigBlankCheck(){ LC_ALL=C awk '{ headerLine = ( $0 ~ /^(👤 |🧵 session |⚙️ system)/ ) ; } NR == 1 && ! headerLine { badCount++ ; } NR > 1 && headerLine != ( previousLine == "" ) { badCount++ ; } $0 == "" { blankCount++ ; } { previousLine = $0 ; } END { print blankCount + 0 ":" badCount + 0 ; }' "$1" ; }
rigAssert "as plain text: an empty line before every header but the first, and nowhere else" \
	"$( rigBlankCheck "$rigTmp/k-ops/000001.plain.001" ):$( LC_ALL=C awk '/^(👤 |🧵 session |⚙️ system)/ { headerCount++ ; } END { print headerCount - 1 ; }' "$rigTmp/k-ops/000001.plain.001" )" "7:0:7"
rigAssert "as plain text: a header keeps its block's span, the first and the last time" \
	"$( LC_ALL=C sed -n 1p "$rigTmp/k-ops/000001.plain.001" )" '👤 *magic-tester* · <!date^1893456060^{time_secs}|00:01:00 UTC>–<!date^1893456074^{time_secs}|00:01:14 UTC>'

echo "-- no code block and no raw transcript line in any post --"
rigAssert "no code fence" "$( LC_ALL=C grep -c -F '```' "$rigTmp/k-ops/000001" )" 0
rigAssert "no transcript line as it came" "$( LC_ALL=C grep -c -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z ' "$rigTmp/k-ops/000001" )" 0
rigAssert "no raw KIND key=val text" \
	"$( LC_ALL=C grep -c -E '(TOOL|ROUND|MSG-OUT|WAIT-RESULT|ASK|ANSWER|SPAWN|HANDBACK|MODEL|START|END|ERROR|RESULT|NOTE|REVIEW|VERDICT|FINAL|RESTART|ENDING) [a-z_-]+=' "$rigTmp/k-ops/000001" )" 0
rigAssert "no body line, no size or outcome token, no message tool's own arguments" \
	"$( LC_ALL=C grep -c -E -e '^> ' -e '[0-9]+B/[0-9]+L' -e ' -> (ok|error|refused)' -e 'secret-ish' "$rigTmp/k-ops/000001" )" 0

echo "-- values are redacted as the transcript redacts them, and escaped --"
cat > "$rigTmp/lines.redact" <<'RIG_REDACT_EOF'
2030-01-01T00:03:00Z TOOL execute cmd="export GH_TOKEN=ghp_abcdefghijklmnopqrstuvwxyz0123 && make" -> ok 3B/1L 1s
2030-01-01T00:03:01Z TOOL SendMessage to=magic-coordinator -> ok 3B/1L 1s
2030-01-01T00:03:01Z MSG-OUT to=magic-coordinator
> token xoxb-123456789012-abcdefghijkl <!here> <@U123> & `code` here
2030-01-01T00:03:02Z TOOL Read path=/x/we`ird<name>.md -> ok 3B/1L 1ms
RIG_REDACT_EOF
rigRender refusal "$rigTmp/k-redact" "$rigTmp/lines.redact" what=x reason='curl -H "Authorization: Bearer abc.def.ghi" with sk-abcdefghijklmnopqrstuvwxyz'
rigAssert "no token is left: in an argument, a message body, a given field" \
	"$( LC_ALL=C grep -c -e 'ghp_abc' -e 'xoxb-1234' -e 'abc.def.ghi' -e 'sk-abcdef' "$rigTmp/k-redact/000001" )" 0
rigAssert "each one reads [redacted], the name or scheme before it kept" \
	"$( rigCount "$rigTmp/k-redact/000001" '💻 execute `export GH_TOKEN=[redacted] &amp;&amp; make` → exit 0 · 1 s' ):$( rigCount "$rigTmp/k-redact/000001" 'reason: curl -H "Authorization: Bearer [redacted]" with [redacted]' )" 1:1
rigAssert "Slack's control characters are escaped, so nothing mentions anyone, and a backtick on a plain line stays a backtick" \
	"$( rigCount "$rigTmp/k-redact/000001" '✉️ SendMessage → *magic-coordinator*: "token [redacted] &lt;!here&gt; &lt;@U123&gt; &amp; `code` here"' )" 1
rigAssert "a backtick in a value inside a code span of the template is U+02CB there, so the span stays whole and reads as written" "$( rigCount "$rigTmp/k-redact/000001" '📖 Read `weˋird&lt;name&gt;.md` → 3 B' )" 1
rigAssert "the plain-text rendering holds the same two lines, escaped the same once" \
	"$( rigCount "$rigTmp/k-redact/000001.plain.001" '✉️ SendMessage → *magic-coordinator*: "token [redacted] &lt;!here&gt; &lt;@U123&gt; &amp; `code` here"' ):$( rigCount "$rigTmp/k-redact/000001.plain.001" '📖 Read `weˋird&lt;name&gt;.md` → 3 B' )" 1:1
rigAssert "nothing is sent as %60, and nothing is escaped twice: in the boxes, the notification text and the plain text" \
	"$( LC_ALL=C awk '/%60|&amp;amp;|&amp;lt;|&amp;gt;/ { lineCount++ ; } END { print lineCount + 0 ; }' "$rigTmp/k-redact/000001.blocks" "$rigTmp/k-redact/000001.text" "$rigTmp/k-redact/000001".plain.* )" 0
: > "$rigTmp/lines.ticks"
rigRender start "$rigTmp/k-ticks" "$rigTmp/lines.ticks" started-by=magic-tester 'session-id=ab`c&d' 'what=rig & <what> `w`' 'task-text=No operation lists open `warning-*` items & <none>' 'routine=ro`ut&ine'
rigAssert "a task text with backticks in a start post reads as written, its control characters escaped once" "$( rigCount "$rigTmp/k-ticks/000001" 'No operation lists open `warning-*` items &amp; &lt;none&gt;' )" 1
rigAssert "a given value on a plain line keeps its backticks" "$( rigCount "$rigTmp/k-ticks/000001" '▶️ run start — rig &amp; &lt;what&gt; `w`' )" 1
rigAssert "a given value inside a code span has U+02CB for its backtick, its control characters escaped once" "$( rigCount "$rigTmp/k-ticks/000001" 'routine: `roˋut&amp;ine`' )" 1
rigAssert "a title is rich text: a value in its code span is sent as it is, backtick and ampersand" "$( LC_ALL=C grep -c -F '{"type":"text","text":"ab`c&d","style":{"code":true}}' "$rigTmp/k-ticks/000001.blocks" )" 1
rigAssert "the plain-text rendering escapes for its own form: its header's code span whole, the same lines under it" \
	"$( rigCount "$rigTmp/k-ticks/000001.plain.001" '🧵 session `abˋc&amp;d`' ):$( rigCount "$rigTmp/k-ticks/000001.plain.001" 'No operation lists open `warning-*` items &amp; &lt;none&gt;' ):$( rigCount "$rigTmp/k-ticks/000001.plain.001" 'routine: `roˋut&amp;ine`' )" 1:1:1
rigAssert "the notification text names the boxes by their titles, a backtick as it is and a control character escaped once" "$(< "$rigTmp/k-ticks/000001.text" )" 'session ab`c&amp;d, magic-tester (run abcdef01) · 4 lines'
rigAssert "nothing of the start post is sent as %60, and nothing is escaped twice" "$( LC_ALL=C awk '/%60|&amp;amp;|&amp;lt;|&amp;gt;/ { lineCount++ ; } END { print lineCount + 0 ; }' "$rigTmp/k-ticks/000001.blocks" "$rigTmp/k-ticks/000001.text" "$rigTmp/k-ticks/000001".plain.* )" 0
rigAssert "the operations given to a kind follow its own box" "$( LC_ALL=C awk '/^BOX / { printf "%s ", $2 ; }' "$rigTmp/k-redact/000001" )" "[gear] [bust_in_silhouette] "
rigAssert "what is sent is JSON all the same: a quote and a backslash in a value are escaped in it" \
	"$( printf '%s\n' '2030-01-01T00:03:05Z NOTE by=magic-tester' '> say "hi" and c:\dir\new' > "$rigTmp/lines.json" ; rigRender feed "$rigTmp/k-json" "$rigTmp/lines.json" ; sed -n 2p "$rigTmp/k-json/000001" ):$( LC_ALL=C grep -c -F 'say \"hi\" and c:\\dir\\new' "$rigTmp/k-json/000001.blocks" )" \
	'🗒️ note by *magic-tester*: "say "hi" and c:\dir\new":1'

echo "-- one post holds several subjects' blocks, a header each time the subject changes --"
cat > "$rigTmp/lines.blocks" <<'RIG_BLOCKS_EOF'
2030-01-01T00:04:00Z TOOL Read path=/x/one-of-them.md -> ok 10B/1L 1ms
2030-01-01T00:04:01Z NOTE by=magic-coordinator
> the coordinator notes
2030-01-01T00:04:02Z NOTE by=tooling
> no member wrote this one
2030-01-01T00:04:03Z VERDICT item=rig-item kind=verdict by=magic-coordinator text="accepted: ok"
2030-01-01T00:04:04Z TOOL Glob pattern=*.md -> ok 10B/2L 1ms
housekeeping: one line of the tooling
2030-01-01T00:04:05Z TOOL Read path=/x/two-of-them.md -> ok 10B/1L 1ms
2030-01-01T00:04:05Z TOOL Read path=/x/three-of-them.md -> ok 10B/1L 1ms
2030-01-01T00:04:06Z TOOL Edit path=/x/two-of-them.md -> error "ERROR: old_string not found" 30B/1L 1ms
RIG_BLOCKS_EOF
MDAT_SKILLSET_ROOT="$rigTmp/skills" rigRender feed "$rigTmp/k-blocks" "$rigTmp/lines.blocks"
rigAssert "one post: no split on a change of member or subject" "$( find "$rigTmp/k-blocks" -maxdepth 1 -name '*.blocks' | LC_ALL=C grep -c . )" 1
rigAssert "one container per run of a subject, in order: the same member again after another member, the member's run and the system" \
	"$( rigFlat "$rigTmp/k-blocks/000001.blocks" | LC_ALL=C grep -c -x -E 'blocks\.[0-9]+\.type=container' ):$( LC_ALL=C grep -e '^BOX ' "$rigTmp/k-blocks/000001" )" "7:$( printf '%s\n' \
		'BOX [bust_in_silhouette] magic-tester | <!date^1893456240^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>' \
		'BOX [bust_in_silhouette] magic-coordinator | <!date^1893456241^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>' \
		'BOX [bust_in_silhouette] magic-tester | <!date^1893456242^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>' \
		'BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <!date^1893456243^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>' \
		'BOX [bust_in_silhouette] magic-tester | <!date^1893456244^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>' \
		'BOX [gear] system' \
		'BOX [bust_in_silhouette] magic-tester | <!date^1893456245^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>' )"
rigAssert "each box's lines are its block's, in the order given" \
	"$( LC_ALL=C awk '/^BOX / { printf "%s|", $2 ; next ; } { printf "%s ", $1 ; } END { print "" ; }' "$rigTmp/k-blocks/000001" )" \
	'[bust_in_silhouette]|📖 [bust_in_silhouette]|🗒️ [bust_in_silhouette]|🗒️ [bust_in_silhouette]|⚖️ [bust_in_silhouette]|📁 [gear]|• [bust_in_silhouette]|📖 📖 ⛔ '
rigAssert "each box stands for its block: no block outside one, no odd child, no divider, no quote bar, no empty line" "$( rigShape "$rigTmp/k-blocks/000001.blocks" )" 0:0:0:0:0
rigAssert "the post's short text names its boxes, each once, and counts its lines" "$(< "$rigTmp/k-blocks/000001.text" )" 'magic-tester, magic-coordinator, magic-tester (run abcdef01), system · 9 lines'
rigAssert "as plain text each block stands apart: an empty line before every header but the first, and nowhere else" "$( rigBlankCheck "$rigTmp/k-blocks/000001.plain.001" )" "6:0"
rigAssert "a by= naming no member of the team stays in the post's member's box" \
	"$( LC_ALL=C awk '/^BOX / { boxHeader = $0 ; next ; } index( $0, "by *tooling*" ) > 0 { print boxHeader ; }' "$rigTmp/k-blocks/000001" )" 'BOX [bust_in_silhouette] magic-tester | <!date^1893456242^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>'
## A session's close as a real transcript has it: the dismissal, the Wait it ended, then the end, in a row.
printf '%s\n' '2030-01-01T00:04:10Z TOOL Wait mode=continue -> ok 52B/1L 7m34s' '2030-01-01T00:04:10Z WAIT-RESULT' '> WAIT-RESULT: TIMEOUT (455s) NEXT: Wait mode=continue' \
	'2030-01-01T00:04:11Z ENDING item=rig-item kind=dismissed by=magic-coordinator text="review-wait-expired"' \
	'2030-01-01T00:04:11Z TOOL Wait mode=continue -> ok 203B/3L 424ms' '2030-01-01T00:04:11Z DISMISSED' '> WAIT-RESULT: DISMISSED' '> WAIT-DISMISSED-BY: tooling (review-wait-expired)' \
	'2030-01-01T00:04:12Z END outcome=succeeded exit=0' > "$rigTmp/lines.close"
rigRender activity "$rigTmp/k-close" "$rigTmp/lines.close" what=rig-close
rigAssert "the dismissal, its Wait and the end share one run box; a box repeats only after another subject" \
	"$( rigMask < "$rigTmp/k-close/000001" | LC_ALL=C tr '\n' '|' )" \
	'BOX [gear] system | run `abcdef01` · <date {date_short_pretty} at {time}>|📋 rig-close|BOX [bust_in_silhouette] magic-tester | <date {date_short_pretty} at {time}>|⏳ Wait → TIMEOUT 455 s · 7 m 34 s|BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <date {date_short_pretty} at {time}>|🛑 dismissed `rig-item` by *magic-coordinator*: review-wait-expired|⏳ Wait → DISMISSED by *tooling*: "review-wait-expired" · 424 ms|🏁 run end · succeeded · exit 0|'
rigAssert "that run box's date is its first line's, 00:04:11, one token and no range to its last" \
	"$( LC_ALL=C grep -c -x -F 'BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <!date^1893456251^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>' "$rigTmp/k-close/000001" )" 1
rigAssert "the same as plain text: headers with their spans, an empty line between blocks" \
	"$( rigMask < "$rigTmp/k-close/000001.plain.001" | LC_ALL=C tr '\n' '|' | LC_ALL=C sed 's/|$//' )" \
	'⚙️ system · run `abcdef01`|📋 rig-close||👤 *magic-tester* · <date {time_secs}>|⏳ Wait → TIMEOUT 455 s · 7 m 34 s||👤 *magic-tester* (run `abcdef01`) · <date {time_secs}>–<date {time_secs}>|🛑 dismissed `rig-item` by *magic-coordinator*: review-wait-expired|⏳ Wait → DISMISSED by *tooling*: "review-wait-expired" · 424 ms|🏁 run end · succeeded · exit 0'

echo "-- the agent's own description leads the line, and a command reads without its boilerplate --"
cat > "$rigTmp/lines.intent" <<'RIG_INTENT_EOF'
2030-01-01T00:07:00Z TOOL execute cmd="DistroSystemContext --distro-from-source ; Require DistroAgentsTools ; Distro DistroAgentsItems --get-board-item magic-tester task-x.md" -> ok 30B/2L 64ms | "Reading the task item"
2030-01-01T00:07:01Z TOOL execute cmd="DistroSystemContext --distro-from-source ; Require DistroAgentsTools ; Distro DistroAgentsKnowledge --member-help magic-tester" -> ok 30B/2L 60ms
2030-01-01T00:07:02Z TOOL mcp__myx_distro__Skill name=magic-team file=magic-team.armed.md -> ok 5701B/66L 49ms | "Checking the board rules"
2030-01-01T00:07:03Z TOOL Agent agent=keeper-myx -> ok 200B/5L 3.0s | "Spawn the README keeper"
2030-01-01T00:07:03Z SPAWN agent=keeper-myx
> SESSION_ID=7f12abcd-0000-4000-8000-000000000009
> STATUS=started
2030-01-01T00:07:04Z TOOL SendMessage to=human-owner message="Blocked on the registry, need your call." -> error "ERROR: the send failed (rc=1) and nothing was posted." 60B/1L 66ms | "Ask the owner"
2030-01-01T00:07:05Z TOOL SendMessage to=human-owner message="from the line" -> ok 10B/1L 1.2s
2030-01-01T00:07:05Z MSG-OUT to=human-owner
>
> First real line of the body.
> second line
2030-01-01T00:07:06Z TOOL TodoWrite args=120B -> ok 10B/1L 2ms | "Writing the tests"
2030-01-01T00:07:07Z TOOL execute cmd="DistroSystemContext --distro-from-source" -> ok 1B/1L 5ms
RIG_INTENT_EOF
rigRender feed "$rigTmp/k-intent" "$rigTmp/lines.intent"
## Each wanted line and how often the post holds it, from one pass: the post first, then the list.
LC_ALL=C awk 'FILENAME != "-" { seenCount[$0]++ ; next ; } $0 != "" { print seenCount[$0] + 0 "\t" $0 ; }' "$rigTmp/k-intent"/?????? - > "$rigTmp/want.intent" <<'RIG_INTENT_WANT_EOF' || rigRefuse "the intent post could not be read"
💻 Reading the task item — execute `DistroAgentsItems --get-board-item magic-tester task-x.md` → exit 0 · 64 ms
💻 execute `DistroAgentsKnowledge --member-help magic-tester` → exit 0 · 60 ms
📚 Checking the board rules — Skill `magic-team` · `magic-team.armed.md` → 5.6 KB
🚀 Spawn the README keeper — Agent spawn → *keeper-myx* (session 7f12abcd…) · started
⛔ Ask the owner — SendMessage `human-owner`: "Blocked on the registry, need your call." → error: ERROR: the send failed (rc=1) and nothing was posted.
✉️ SendMessage → *human-owner*: "First real line of the body."
🔧 Writing the tests — TodoWrite → ok
💻 execute `DistroSystemContext --distro-from-source` → exit 0 · 5 ms
RIG_INTENT_WANT_EOF
while IFS=$'\t' read -r rigSeen rigWant ; do
	rigAssert "renders: $rigWant" "$rigSeen" 1
done < "$rigTmp/want.intent"

echo "-- every tool's own description leads its line, ahead of the model's text --"

rigFloorNames="$( bash "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsHarnessMcpMirror.sh 2> /dev/null | LC_ALL=C grep -o '{"name":"[A-Za-z]*"' | LC_ALL=C sed 's/.*"name":"//; s/"$//' ) execute"
: > "$rigTmp/lines.every"
rigEveryTotal=0
for rigName in $rigFloorNames ; do
	rigEveryTotal=$(( rigEveryTotal + 1 ))
	printf '%s' '{"description":"Intent for '"$rigName"'"}' | STL_TS="2030-01-01T00:10:00Z" STL_TOOL="mcp__myx_distro__$rigName" STL_OUTCOME=ok STL_BYTES=10 STL_LINES=1 STL_COMMENT='RIG model text' \
		LC_ALL=C awk -v stlStandalone=tool -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsSessionTranscriptFormat.awk >> "$rigTmp/lines.every"
done
rigRender feed "$rigTmp/k-every" "$rigTmp/lines.every"
rigAssert "every tool's line leads with its own description (read from the floor, so never vacuous)" \
	"$( RIG_NAMES="$rigFloorNames" LC_ALL=C awk '
		BEGIN { nameCount = split( ENVIRON["RIG_NAMES"], toolName ) ; }
		{ for ( nameNo = 1 ; nameNo <= nameCount ; nameNo++ ) { if ( index( $0, "Intent for " toolName[nameNo] " — " ) > 0 ) { lineCount[nameNo]++ ; } ; } ; }
		END {
			for ( nameNo = 1 ; nameNo <= nameCount ; nameNo++ ) { if ( lineCount[nameNo] == 1 ) { ledCount++ ; } else { print "        not led: " toolName[nameNo] > "/dev/stderr" ; } ; }
			print ledCount + 0 ;
		}' "$rigTmp/k-every"/?????? ):$( [ "$rigEveryTotal" -gt 20 ] && echo floor-read )" "$rigEveryTotal:floor-read"
rigAssert "and the model's text before the call is on none of them" "$( LC_ALL=C awk '/RIG model text/ { lineCount++ ; } END { print lineCount + 0 ; }' "$rigTmp/k-every"/?????? )" 0
rigAssert "a read line, exactly: the description, then the tool" "$( LC_ALL=C awk '$0 == "📖 Intent for Read — Read → 10 B" { lineCount++ ; } END { print lineCount + 0 ; }' "$rigTmp/k-every"/?????? )" 1
: > "$rigTmp/lines.todo"
for rigName in TodoWrite mcp__myx_distro__CheckList ; do
	printf '%s' '{"todos":[{"content":"Run it","status":"pending","activeForm":"Running it"},{"content":"Check '"$rigName"'","status":"in_progress","activeForm":"Checking '"$rigName"'"}]}' \
		| STL_TS="2030-01-01T00:11:00Z" STL_TOOL="$rigName" STL_OUTCOME=ok STL_BYTES=10 STL_LINES=1 STL_COMMENT='RIG model text' \
		LC_ALL=C awk -v stlStandalone=tool -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsSessionTranscriptFormat.awk >> "$rigTmp/lines.todo"
done
rigRender feed "$rigTmp/k-todo" "$rigTmp/lines.todo"
rigAssert "a TodoWrite line leads with its item in progress" "$( LC_ALL=C awk 'index( $0, "Checking TodoWrite — " ) { lineCount++ ; } END { print lineCount + 0 ; }' "$rigTmp/k-todo"/?????? )" 1
rigAssert "a CheckList line leads with its item in progress" "$( LC_ALL=C awk 'index( $0, "Checking mcp__myx_distro__CheckList — " ) { lineCount++ ; } END { print lineCount + 0 ; }' "$rigTmp/k-todo"/?????? )" 1
rigAssert "and the model's text before the call is on neither" "$( LC_ALL=C awk '/RIG model text/ { lineCount++ ; } END { print lineCount + 0 ; }' "$rigTmp/k-todo"/?????? )" 0

echo "-- a Wait says how it resolved, from whom, and what it waited on where that changed --"

cat > "$rigTmp/lines.wait" <<'RIG_WAIT_EOF'
2030-01-01T00:08:00Z TOOL Wait sources="slack:magic-team ask:2dc1d732-8ee1-4438-94e7-9d8148c8e71b" -> ok 900B/12L 30.0s
2030-01-01T00:08:00Z WAIT-RESULT
> WAIT-RESULT: RECEIVED
> # sources: slack:magic-team ask:2dc1d732-8ee1-4438-94e7-9d8148c8e71b
> # --- what that source holds now follows ---
> 1791523076.323569 | U0BOT | [sender: magic-devops] :wrench: *_magic-devops_* → @here. Handback  the &lt;b&gt; check, see <https://example.invalid/x|the board>
> more text of it
> 1791523076.325939 | U0BOT | [sender: magic-architect] *_magic-architect_* @magic-architect → @here. armed
> # --- end ---
2030-01-01T00:08:01Z TOOL Wait mode=continue -> ok 900B/12L 10.0s
2030-01-01T00:08:01Z WAIT-RESULT
> WAIT-RESULT: RECEIVED
> # sources: slack:magic-team ask:2dc1d732-8ee1-4438-94e7-9d8148c8e71b
> 1791523580.607129 | U0RIGOWNER | 
> 1. recheck
> # --- pending reply 2dc1d732, as the asking call would take it ---
> ASK-RESULT: RECEIVED
> VERDICT: YES
2030-01-01T00:08:02Z TOOL Wait sources="slack:CRIG:1791524417.723279:conversation slack:DRIG:1791524417.723279" -> ok 60B/1L 5.0s
2030-01-01T00:08:02Z WAIT-RESULT
> WAIT-RESULT: TIMEOUT (5s) NEXT: Wait mode=continue
2030-01-01T00:08:03Z TOOL Wait -> ok 200B/3L 1.0s
2030-01-01T00:08:03Z DISMISSED
> WAIT-RESULT: DISMISSED
> WAIT-DISMISSED-BY: CRIG:1791525000.000100
> 1791525000.000100 | U0BOT | [sender: magic-coordinator] DISMISSED
2030-01-01T00:08:04Z TOOL Wait -> ok 200B/3L 1.0s
2030-01-01T00:08:04Z DISMISSED
> WAIT-RESULT: DISMISSED
> WAIT-DISMISSED-BY: tooling (review-wait-expired: no verdict within 3600s)
RIG_WAIT_EOF
rigRender feed "$rigTmp/k-wait" "$rigTmp/lines.wait"
## Each wanted line and how often the post holds it, from one pass: the post first, then the list.
LC_ALL=C awk 'FILENAME != "-" { seenCount[$0]++ ; next ; } $0 != "" { print seenCount[$0] + 0 "\t" $0 ; }' "$rigTmp/k-wait"/?????? - > "$rigTmp/want.wait" <<'RIG_WAIT_WANT_EOF' || rigRefuse "the wait post could not be read"
⏳ Wait → RECEIVED from *magic-devops*: "Handback  the &lt;b&gt; check, see the board" (+1 more) · on: magic-team, ask:2dc1d732 · 30.0 s
⏳ Wait → answered YES from *human-owner*: "1. recheck" · 10.0 s
⏳ Wait → TIMEOUT 5 s · on: +thread +DM reply −magic-team −ask:2dc1d732 · 5.0 s
⏳ Wait → DISMISSED by *magic-coordinator* · 1.0 s
⏳ Wait → DISMISSED by *tooling*: "review-wait-expired: no verdict within 3600s" · 1.0 s
RIG_WAIT_WANT_EOF
while IFS=$'\t' read -r rigSeen rigWant ; do
	rigAssert "renders: $rigWant" "$rigSeen" 1
done < "$rigTmp/want.wait"
rigAssert "no member-send author line and no raw Slack link reach a post" "$( LC_ALL=C awk '/\[sender:|\*_|https:\/\/example/ { lineCount++ ; } END { print lineCount + 0 ; }' "$rigTmp/k-wait"/* )" 0
## A feed post's session keeps its last set, so the next post shows a Wait's set only where it changed.
type AgentsEventTrackFeedOpen > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackFeed.include
AgentsEventTrackFeedOpen "$rigRenderSid" "CRIG:1.2" "$rigTmp/render-ws"
rigRender feed "$rigTmp/k-wait" "$rigTmp/lines.wait"
rigAssert "a feed post leaves its session's last Wait set beside its feed" "$(< "$rigTmp/render-ws/.local/agents/sessions/$rigRenderSid/event-track.wait-on" )" 'thread|DM reply'
printf '%s\n' '2030-01-01T00:09:00Z TOOL Wait sources="slack:CRIG:1791524999.000001:conversation slack:DRIG:1791524999.000001" -> ok 60B/1L 2.0s' \
	'2030-01-01T00:09:01Z TOOL Wait sources="slack:CRIG:1791524999.000001:conversation inbox:magic-tester" -> ok 60B/1L 2.0s' > "$rigTmp/lines.wait2"
rigRender feed "$rigTmp/k-wait2" "$rigTmp/lines.wait2"
rigAssert "the next post: the same set says nothing, a changed one only the change" \
	"$( LC_ALL=C awk '/^⏳/ { printf "%s|", $0 ; }' "$rigTmp/k-wait2/000001" )" '⏳ Wait · 2.0 s|⏳ Wait · on: +inbox −DM reply · 2.0 s|'
rigRender activity "$rigTmp/k-wait3" "$rigTmp/lines.wait2" what=x
rigAssert "only a feed post reads or keeps it: any other shows its first Wait's set whole" \
	"$( LC_ALL=C grep -c -F '⏳ Wait · on: thread, DM reply · 2.0 s' "$rigTmp/k-wait3/000001" ):$(< "$rigTmp/render-ws/.local/agents/sessions/$rigRenderSid/event-track.wait-on" )" '1:thread|inbox'
rm -rf "$rigTmp/render-ws/.local/agents"
## RETURNED, and UNCLASSIFIED still in transcripts, render as received, never answered.
for rigWord in RETURNED UNCLASSIFIED YES ; do
	printf '%s\n' '2030-01-01T00:09:10Z TOOL Wait sources="ask:2dc1d732-8ee1-4438-94e7-9d8148c8e71b" -> ok 300B/6L 4.0s' '2030-01-01T00:09:10Z WAIT-RESULT' \
		'> WAIT-RESULT: RECEIVED' '> 1791523580.607129 | U0RIGOWNER | which one is faster?' '> ASK-RESULT: RECEIVED' "> VERDICT: $rigWord" > "$rigTmp/lines.returned"
	rigRender activity "$rigTmp/k-returned" "$rigTmp/lines.returned" what=x
	rigWant='⏳ Wait → RECEIVED from *human-owner*: "which one is faster?" · on: ask:2dc1d732 · 4.0 s'
	[ "$rigWord" != "YES" ] || rigWant='⏳ Wait → answered YES from *human-owner*: "which one is faster?" · on: ask:2dc1d732 · 4.0 s'
	rigAssert "a Wait whose ask said VERDICT: $rigWord renders: $rigWant" "$( LC_ALL=C grep '^⏳' "$rigTmp/k-returned/000001" )" "$rigWant"
done

echo "-- Slack's limits hold, fixed in code, and nothing is cut inside a line or a date token --"

## A file's characters as Slack counts them (UTF-16), its last newline not part of the text.
rigChars(){ LC_ALL=C awk '{ lineText = $0 ; gsub( /[\200-\277]/, "", lineText ) ; astralCount = gsub( /[\360-\367]/, "", lineText ) ; charCount += length( lineText ) + 2 * astralCount + 1 ; } END { print charCount - 1 ; }' "$1" ; }
rigOpsOf(){ LC_ALL=C awk '{ restText = $0 ; while ( match( restText, /(file-number|rig-item)-[0-9]+/ ) ) { markName = substr( restText, RSTART, RLENGTH ) ; restText = substr( restText, RSTART + RLENGTH ) ; markPrefix = ( index( markName, "rig-item-" ) == 1 ? "v" : "" ) ; sub( /^.*-0*/, "", markName ) ; printf "%s%s ", markPrefix, markName ; } ; }' "$@" ; }
rigLongCount=300
## Long file names: a line shows a path by its file name alone, and the plain text must need more than two posts of 8192 characters.
LC_ALL=C awk -v lineTotal="$rigLongCount" 'BEGIN { for ( lineNo = 1 ; lineNo <= lineTotal ; lineNo++ ) { printf "2030-01-01T00:%02d:%02dZ TOOL Read path=/a/long/enough/path/file-number-%03d-named-long-enough-for-three-plain-text-posts.md -> ok 10B/1L 1ms\n", 5 + int( lineNo / 60 ), lineNo % 60, lineNo ; if ( lineNo % 25 == 0 ) { printf "2030-01-01T00:%02d:%02dZ VERDICT item=rig-item-%03d by=magic-tester text=\"accepted\"\n", 5 + int( lineNo / 60 ), lineNo % 60, lineNo ; } ; } ; }' > "$rigTmp/lines.long"
rigLongOps="$( LC_ALL=C awk -v lineTotal="$rigLongCount" 'BEGIN { for ( lineNo = 1 ; lineNo <= lineTotal ; lineNo++ ) { printf "%d ", lineNo ; if ( lineNo % 25 == 0 ) { printf "v%d ", lineNo ; } ; } ; }' )"
rigRender feed "$rigTmp/k-long" "$rigTmp/lines.long"
rigAssert "300 operations in 24 runs of a subject are one post: 24 boxes, 48 blocks with their sections, within the 50" \
	"$( find "$rigTmp/k-long" -maxdepth 1 -name '*.blocks' | LC_ALL=C grep -c . ):$( rigFlat "$rigTmp/k-long/000001.blocks" | LC_ALL=C grep -c -x -E 'blocks\.[0-9]+\.type=container' ):$( rigFlat "$rigTmp/k-long/000001.blocks" | LC_ALL=C grep -c -E '^blocks\.[0-9]+(\.child_blocks\.[0-9]+)?\.type=' )" 1:24:48
rigAssert "the operations in its boxes are every one given, in order, once" "$( rigOpsOf "$rigTmp/k-long"/?????? )" "$rigLongOps"
rigAssert "and nothing else: one line per operation, besides the box titles" \
	"$( LC_ALL=C awk '! /^BOX / { lineCount++ ; } END { print lineCount + 0 ; }' "$rigTmp/k-long"/?????? )" "$(( rigLongCount + rigLongCount / 25 ))"

echo "-- a section's text is at most 3000 characters: a long block has further sections, cut between lines --"
LC_ALL=C awk 'BEGIN { for ( lineNo = 1 ; lineNo <= 200 ; lineNo++ ) { printf "2030-01-01T01:%02d:%02dZ TOOL Read path=/a/long/enough/path/file-number-%03d.md -> ok 10B/1L 1ms\n", int( lineNo / 60 ), lineNo % 60, lineNo ; } ; }' > "$rigTmp/lines.sect"
rigRender feed "$rigTmp/k-sect" "$rigTmp/lines.sect"
rigSectMax="$( rigTextMax "$rigTmp/k-sect/000001.blocks" section )"
rigAssert "200 lines of one member, about 7400 characters: one post, one box, three sections" \
	"$( find "$rigTmp/k-sect" -maxdepth 1 -name '*.blocks' | LC_ALL=C grep -c . ):$( rigFlat "$rigTmp/k-sect/000001.blocks" | LC_ALL=C grep -c -x -E 'blocks\.[0-9]+\.type=container' ):$( rigFlat "$rigTmp/k-sect/000001.blocks" | LC_ALL=C sed -n 's/^blocks\.0\.child_blocks=\[//p' )" 1:1:3
rigAssert "no section over 3000 characters, and each filled to its last whole line" \
	"$( [ "$rigSectMax" -le 3000 ] && printf within || printf 'over: %s' "$rigSectMax" ):$( [ "$rigSectMax" -gt 2900 ] && printf filled || printf 'short: %s' "$rigSectMax" )" within:filled
rigAssert "never cut inside a line: every line of every section is whole, in order, once" \
	"$( LC_ALL=C grep -c -x -E '📖 Read `file-number-[0-9]{3}\.md` → 10 B' "$rigTmp/k-sect/000001" ):$( rigOpsOf "$rigTmp/k-sect/000001" )" "200:$( printf '%s ' {1..200} )"
rigAssert "the box's one date is its first line's" "$( LC_ALL=C sed -n 1p "$rigTmp/k-sect/000001" )" 'BOX [bust_in_silhouette] magic-tester | <!date^1893459601^{date_short_pretty} at {time}|2030-01-01 01:00 UTC>'
## Characters, not bytes: lines of two-byte letters, under Slack's section limit in characters and over it in bytes.
rigWideLine="housekeeping: $( LC_ALL=C awk 'BEGIN { for ( charNo = 1 ; charNo <= 60 ; charNo++ ) { printf "\321\217" ; } ; }' )"
for rigLineNo in {1..30} ; do printf '%s\n' "$rigWideLine" ; done > "$rigTmp/lines.wide"
rigRender feed "$rigTmp/k-wide" "$rigTmp/lines.wide"
rigAssert "counted in characters: over 3000 bytes and under 3000 characters is one section" \
	"$( rigFlat "$rigTmp/k-wide/000001.blocks" | LC_ALL=C sed -n 's/^blocks\.0\.child_blocks=\[//p' ):$( [ "$( LC_ALL=C wc -c < "$rigTmp/k-wide/000001.blocks" )" -gt 3000 ] && printf over || printf under ):$( [ "$( rigTextMax "$rigTmp/k-wide/000001.blocks" section )" -le 3000 ] && printf within || printf over )" \
	"1:over:within"
for rigLineNo in {1..10} ; do printf '%s\n' "$rigWideLine" ; done >> "$rigTmp/lines.wide"
rigRender feed "$rigTmp/k-wide" "$rigTmp/lines.wide"
rigAssert "control: 40 such lines, over 3000 characters, are two sections, each within" \
	"$( rigFlat "$rigTmp/k-wide/000001.blocks" | LC_ALL=C sed -n 's/^blocks\.0\.child_blocks=\[//p' ):$( [ "$( rigTextMax "$rigTmp/k-wide/000001.blocks" section )" -le 3000 ] && printf within || printf over )" "2:within"
for rigLineNo in {1..40} ; do printf '%s\n' "$rigWideLine" ; done >> "$rigTmp/lines.wide"
rigRender feed "$rigTmp/k-wide" "$rigTmp/lines.wide"
rigAssert "as plain text, counted in characters too: over 8192 bytes and under 8192 characters is one post" \
	"$( find "$rigTmp/k-wide" -maxdepth 1 -name '*.plain.*' | LC_ALL=C grep -c . ):$( [ "$( LC_ALL=C wc -c < "$rigTmp/k-wide/000001.plain.001" )" -gt 8192 ] && printf over || printf under ):$( [ "$( rigChars "$rigTmp/k-wide/000001.plain.001" )" -le 8192 ] && printf within || printf over )" \
	"1:over:within"
for rigLineNo in {1..80} ; do printf '%s\n' "$rigWideLine" ; done >> "$rigTmp/lines.wide"
rigRender feed "$rigTmp/k-wide" "$rigTmp/lines.wide"
rigAssert "control: 160 such lines, over 8192 characters, are two plain-text posts, each within" \
	"$( for rigCheckPost in "$rigTmp/k-wide"/000001.plain.* ; do [ "$( rigChars "$rigCheckPost" )" -le 8192 ] && printf within || printf over ; printf ' ' ; done )" "within within "

echo "-- a date token is never cut in two: it goes whole, or not at all --"
rigToken='<!date^1893456000^{date_num} {time}|2030-01-01 00:00 UTC>'
rigPad="$( LC_ALL=C awk 'BEGIN { for ( charNo = 1 ; charNo <= 2950 ; charNo++ ) { printf "x" ; } ; }' )"
rigRender notice "$rigTmp/k-cut" /dev/null what="$rigPad $rigToken and a tail"
rigAssert "a line over 3000 characters is cut, with its ellipsis, before a token the cut would fall inside" \
	"$( [ "$( rigTextMax "$rigTmp/k-cut/000001.blocks" section )" -le 3000 ] && printf within || printf over ):$( LC_ALL=C sed -n 2p "$rigTmp/k-cut/000001" | LC_ALL=C grep -c -e '<!date' -e '!date' -e 'UTC' ):$( LC_ALL=C sed -n 2p "$rigTmp/k-cut/000001" | LC_ALL=C grep -c 'x …$' )" within:0:1
rigRender notice "$rigTmp/k-cut" /dev/null what="${rigPad:0:2900} $rigToken and a tail ${rigPad:0:100}"
rigAssert "control: a token that ends before the cut stays whole, and the cut comes after it" \
	"$( [ "$( rigTextMax "$rigTmp/k-cut/000001.blocks" section )" -le 3000 ] && printf within || printf over ):$( LC_ALL=C sed -n 2p "$rigTmp/k-cut/000001" | LC_ALL=C grep -c -F "$rigToken and a tail x" ):$( LC_ALL=C sed -n 2p "$rigTmp/k-cut/000001" | LC_ALL=C grep -c '…$' )" within:1:1

echo "-- a box has at most 10 children: a longer block goes on in a further box with the same title --"
LC_ALL=C awk 'BEGIN { for ( lineNo = 1 ; lineNo <= 1000 ; lineNo++ ) { printf "2030-01-01T%02d:%02d:%02dZ TOOL Read path=/a/long/enough/path/file-number-%04d.md -> ok 10B/1L 1ms\n", 2 + int( lineNo / 3600 ), int( lineNo / 60 ) % 60, lineNo % 60, lineNo ; } ; }' > "$rigTmp/lines.kids"
rigRender feed "$rigTmp/k-kids" "$rigTmp/lines.kids"
rigAssert "1000 lines of one member, 13 sections: one post, two boxes, 10 children in the first and the rest in the second" \
	"$( find "$rigTmp/k-kids" -maxdepth 1 -name '*.blocks' | LC_ALL=C grep -c . ):$( rigFlat "$rigTmp/k-kids/000001.blocks" | LC_ALL=C awk 'sub( /^blocks\.[0-9]*\.child_blocks=\[/, "" ) { printf "%s ", $0 ; }' ):$( rigFlat "$rigTmp/k-kids/000001.blocks" | LC_ALL=C grep -c -E '^blocks\.[0-9]+(\.child_blocks\.[0-9]+)?\.type=' )" "1:10 3 :15"
rigAssert "the further box has the same title" "$( rigTitle "$rigTmp/k-kids/000001.blocks" 1 )" "$( rigTitle "$rigTmp/k-kids/000001.blocks" 0 )"
rigAssert "and its subtitle is one date, the time of its own first line" \
	"$( LC_ALL=C awk '/^BOX / { boxCount++ ; if ( boxCount == 2 ) { dateAt = $0 ; sub( /.*<!date\^/, "", dateAt ) ; sub( /\^.*/, "", dateAt ) ; wantLine = 1 ; } ; next ; } wantLine { lineNo = $0 ; sub( /.*file-number-0*/, "", lineNo ) ; sub( /\.md.*/, "", lineNo ) ; print ( dateAt == 1893463200 + lineNo ? "its own first line" : "not: " dateAt " for line " lineNo ) ; wantLine = 0 ; }' "$rigTmp/k-kids/000001" )" 'its own first line'
rigAssert "no section over 3000 characters, every line whole, in order, once" \
	"$( [ "$( rigTextMax "$rigTmp/k-kids/000001.blocks" section )" -le 3000 ] && printf within || printf over ):$( rigOpsOf "$rigTmp/k-kids/000001" | cksum )" "within:$( printf '%s ' {1..1000} | cksum )"

echo "-- a post has at most 50 blocks, a box's children counted too: what is beyond goes in the next post --"
rigManyCount=60
LC_ALL=C awk -v lineTotal="$rigManyCount" 'BEGIN { for ( lineNo = 1 ; lineNo <= lineTotal ; lineNo++ ) { printf "2030-01-01T03:%02d:%02dZ TOOL Read path=/a/long/enough/path/file-number-%03d.md -> ok 10B/1L 1ms\n", int( lineNo / 60 ), lineNo % 60, lineNo ; printf "2030-01-01T03:%02d:%02dZ VERDICT item=rig-item-%03d by=magic-tester text=\"accepted\"\n", int( lineNo / 60 ), lineNo % 60, lineNo ; } ; }' > "$rigTmp/lines.many"
rigRender feed "$rigTmp/k-many" "$rigTmp/lines.many"
rigAssert "120 runs of a subject, 240 blocks: five posts, none over 50 blocks, each full but the last" \
	"$( find "$rigTmp/k-many" -maxdepth 1 -name '*.blocks' | LC_ALL=C grep -c . ):$( for rigCheckPost in "$rigTmp/k-many"/*.blocks ; do printf '%s ' "$( rigFlat "$rigCheckPost" | LC_ALL=C grep -c -E '^blocks\.[0-9]+(\.child_blocks\.[0-9]+)?\.type=' )" ; done )" "5:50 50 50 50 40 "
rigAssert "children are counted: 25 boxes and their 25 sections fill a post" \
	"$( rigFlat "$rigTmp/k-many/000001.blocks" | LC_ALL=C grep -c -x -E 'blocks\.[0-9]+\.type=container' ):$( rigFlat "$rigTmp/k-many/000001.blocks" | LC_ALL=C grep -c -E '^blocks\.[0-9]+\.child_blocks\.[0-9]+\.type=' )" 25:25
rigAssert "a post is cut between boxes: each opens with a box, and none is anything but boxes" \
	"$( for rigCheckPost in "$rigTmp/k-many"/?????? ; do IFS= read -r rigFirstLine < "$rigCheckPost" ; printf '%s ' "${rigFirstLine:0:3}" ; rigShape "$rigCheckPost.blocks" | LC_ALL=C tr '\n' ' ' ; done )" 'BOX 0:0:0:0:0 BOX 0:0:0:0:0 BOX 0:0:0:0:0 BOX 0:0:0:0:0 BOX 0:0:0:0:0 '
rigAssert "the operations over the posts are every one given, in order, once" "$( rigOpsOf "$rigTmp/k-many"/?????? )" "$( LC_ALL=C awk -v lineTotal="$rigManyCount" 'BEGIN { for ( lineNo = 1 ; lineNo <= lineTotal ; lineNo++ ) { printf "%d v%d ", lineNo, lineNo ; } ; }' )"
rigAssert "each post carries its own short text, none empty" \
	"$(< "$rigTmp/k-many/000001.text" ):$(< "$rigTmp/k-many/000005.text" ):$( for rigCheckPost in "$rigTmp/k-many"/*.text ; do [ -s "$rigCheckPost" ] || printf 'empty ' ; done )" \
	'magic-tester, magic-tester (run abcdef01) · 25 lines:magic-tester, magic-tester (run abcdef01) · 20 lines:'

echo "-- the same post as plain text, for a Slack that refuses its blocks: posts of at most 8192 characters --"
rigCheckOver=0 ; rigCheckHead=0 ; rigCheckFence=0
for rigCheckPost in "$rigTmp/k-long"/000001.plain.* ; do
	[ "$( rigChars "$rigCheckPost" )" -le 8192 ] || rigCheckOver=$(( rigCheckOver + 1 ))
	[ -n "$( LC_ALL=C head -1 "$rigCheckPost" | LC_ALL=C grep -e '^👤 ' -e '^🧵 session ' -e '^⚙️ system' )" ] || rigCheckHead=$(( rigCheckHead + 1 ))
	[ "$( LC_ALL=C grep -c -F '```' "$rigCheckPost" )" = 0 ] || rigCheckFence=$(( rigCheckFence + 1 ))
done
rigAssert "the long post is several plain-text posts" "$( [ "$( find "$rigTmp/k-long" -maxdepth 1 -name '*.plain.*' | LC_ALL=C grep -c . )" -gt 2 ] && printf yes || printf no )" yes
rigAssert "none over 8192 characters, each opening with its block's header, none with a code fence" "$rigCheckOver:$rigCheckHead:$rigCheckFence" 0:0:0
rigAssert "the operations, joined again, are every one given, in order, once" "$( rigOpsOf "$rigTmp/k-long"/000001.plain.* )" "$rigLongOps"
rigAssert "and nothing else: one line per operation, besides the headers and the empty line before each" \
	"$( LC_ALL=C awk 1 "$rigTmp/k-long"/000001.plain.* | LC_ALL=C grep -c -v -e '^👤 ' -e '^🧵 session ' -e '^⚙️ system' -e '^$' )" "$(( rigLongCount + rigLongCount / 25 ))"
rigCheckBad=0
for rigCheckPost in "$rigTmp/k-long"/000001.plain.* ; do case "$( rigBlankCheck "$rigCheckPost" )" in *:0) ;; *) rigCheckBad=$(( rigCheckBad + 1 )) ;; esac ; done
rigAssert "cut into posts, each still opens with its header, an empty line only before its later ones" "$rigCheckBad" 0
rigAssert "each post's plain text holds that post's own lines, no other's: the same operations as its boxes" \
	"$( for rigCheckPost in "$rigTmp/k-many"/?????? ; do [ "$( rigOpsOf "$rigCheckPost".plain.* )" = "$( rigOpsOf "$rigCheckPost" )" ] && printf same || printf differs ; printf ' ' ; done )" 'same same same same same '
echo "-- the knobs are gone: the chunk size and the poll interval are fixed in code --"
LC_ALL=C head -40 "$rigTmp/lines.wide" > "$rigTmp/lines.wide40"
MDAT_EVENT_TRACK_CHUNK_BYTES=300 rigRender feed "$rigTmp/k-wide" "$rigTmp/lines.wide40"
rigAssert "MDAT_EVENT_TRACK_CHUNK_BYTES changes nothing: still one post, and one plain-text post beside it" \
	"$( find "$rigTmp/k-wide" -maxdepth 1 -name '*.blocks' | LC_ALL=C grep -c . ):$( find "$rigTmp/k-wide" -maxdepth 1 -name '*.plain.*' | LC_ALL=C grep -c . )" 1:1
rigAssert "neither knob is read anywhere in sh-lib" \
	"$( LC_ALL=C grep -r -l -e 'MDAT_EVENT_TRACK_CHUNK_BYTES' -e 'MDAT_EVENT_TRACK_POLL_SECONDS' -e 'ETP_CAP' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib" | LC_ALL=C awk 'END { print NR ; }' )" 0
rigAssert "the feed polls every 4 s: with the 7 s window, under 12 s from a line to its send" \
	"$( LC_ALL=C grep -c -e '^	local .*runFeed .* runPoll=4 ' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackFeed.include )" 1
rigAssert "the window is 7 s, in the loop and in the nap, and no 5 s window is left" \
	"$( LC_ALL=C grep -c -e 'runNow - runSince )) -ge 7 ]' -e 'runSince + 7 - runNow' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackFeed.include ):$( LC_ALL=C grep -c -e 'runSince + 5' -e 'runSince )) -ge 5' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackFeed.include )" 2:0

echo "-- no line ends a post early, and the feed sends its posts in order --"
type AgentsEventTrackFeedPost > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackFeed.include
rigPlan(){ ## all (1|0), lines... -- the planner's posts and open post, marks as #POST and #OPEN, lines as their third word
	local planAll="$1"
	shift
	printf '2030-01-01T00:00:00Z %s\n' "$@" | ETF_ALL="$planAll" LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsEventTrackFeedPlan.awk \
		| LC_ALL=C awk '{ gsub( /\001/, "#" ) ; } /^#/ { printf "%s ", $0 ; next ; } { printf "%s ", $2 ; }'
}
rigAssert "ordinary lines stay in the open post" "$( rigPlan 0 'TOOL Read path=/x -> ok' 'ROUND n=1' 'VERDICT item=x' )" '#OPEN TOOL ROUND VERDICT '
rigAssert "an error or a refusal does not end the post: every line stays open, in order" \
	"$( rigPlan 0 'TOOL Read path=/x -> ok' 'TOOL Edit path=/x -> refused "x"' 'TOOL Glob pattern=* -> ok' )" '#OPEN TOOL TOOL TOOL '
rigAssert "fixed in code: no kind of line ends a post, errors, refusals and session events included" \
	"$( rigPlan 0 'ERROR source=cli' 'TOOL Read -> error "x"' 'TOOL Edit -> refused "x"' 'RESULT outcome=error' 'START session=x' 'END outcome=failed' 'MODEL model=m' 'RESTART n=1' 'HANDBACK to=x' 'DISMISSED' 'ENDING item=x' \
		'TOOL Read -> ok' 'ROUND n=1' 'FINAL' 'RESULT outcome=ok' 'REVIEW item=x' 'VERDICT item=x' 'NOTE by=x' 'MSG-OUT to=x' 'WAIT-RESULT' )" \
	'#OPEN ERROR TOOL TOOL RESULT START END MODEL RESTART HANDBACK DISMISSED ENDING TOOL ROUND FINAL RESULT REVIEW VERDICT NOTE MSG-OUT WAIT-RESULT '
MDAT_EVENT_TRACK_BATCH_SECONDS=1 MDAT_EVENT_TRACK_IMMEDIATE_KINDS=ROUND
rigAssert "the knobs are gone: MDAT_EVENT_TRACK_IMMEDIATE_KINDS changes nothing" "$( rigPlan 0 'ROUND n=1' )" '#OPEN ROUND '
unset MDAT_EVENT_TRACK_BATCH_SECONDS MDAT_EVENT_TRACK_IMMEDIATE_KINDS
rigAssert "a call is one unit: a handback's TOOL line goes with it" \
	"$( rigPlan 1 'TOOL Read -> ok' 'TOOL SubagentHandback to=x -> ok' 'HANDBACK to=x' )" '#POST TOOL TOOL HANDBACK #OPEN '
rigAssert "a failed ask keeps its ASK and ANSWER in the one post" \
	"$( rigPlan 1 'TOOL AskUserQuestion to=x -> error "e"' 'ASK to=x' 'ANSWER' 'TOOL Read -> ok' )" '#POST TOOL ASK ANSWER TOOL #OPEN '
rigAssert "with all, the open post goes, whole" "$( rigPlan 1 'TOOL Read -> ok' 'ROUND n=1' )" '#POST TOOL ROUND #OPEN '
## Every send recorded, begun and ended, its lines kept: the order and one at a time show.
: > "$rigTmp/sends"
AgentsEventTrackFeedSend(){ { printf 'BEGIN %s %s %s\n' "$1" "$2" "$3" ; cat ; } >> "$rigTmp/sends" ; sleep 1 ; printf 'END\n' >> "$rigTmp/sends" ; }
rigFeedIn="$( printf '2030-01-01T00:06:%02dZ %s\n' 1 'TOOL Read path=/x/1 -> ok' 2 'NOTE by=x' 3 'TOOL Edit path=/x/3 -> error "e"' 4 'TOOL Read path=/x/4 -> ok' \
	5 'HANDBACK to=x' 6 'TOOL Read path=/x/6 -> ok' 7 'ROUND n=7' )"
rigOpen="$( AgentsEventTrackFeedPost magic-tester "CRIG:9.9" "$rigFeedIn" rig-sid 0 )"
rigAssert "no post goes while the window runs: nothing sent, every line stays open" \
	"$( LC_ALL=C grep -c '^BEGIN ' "$rigTmp/sends" ):$( printf '%s\n' "$rigOpen" | LC_ALL=C awk 'END { print NR ; }' )" '0:7'
rigAssert "strict order: what stays open is every line given, in order, once" \
	"$( printf '%s\n' "$rigOpen" | cksum )" "$( printf '%s\n' "$rigFeedIn" | cksum )"
rigAssert "at the window's end the post goes once, whole, in order" \
	"$( AgentsEventTrackFeedPost magic-tester "CRIG:9.9" "$rigFeedIn" rig-sid 1 > /dev/null ; LC_ALL=C grep -c '^BEGIN magic-tester CRIG:9.9 rig-sid$' "$rigTmp/sends" ):$( LC_ALL=C grep -v -e '^BEGIN ' -e '^END$' "$rigTmp/sends" | cksum )" "1:$( printf '%s\n' "$rigFeedIn" | cksum )"
## A process this check keeps is signalled through the rig's one helper (sh-test/check-fixtures/rig-processes.include.sh), by when it began.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package: sh-test/check-fixtures/rig-processes.include.sh"
## The real poster loop, asked for by MDAT_SPAWN_PROXY_OWN_FEED: two lines 5 s apart go in one post.
AgentsEventTrackFeedOpen rig-run "CRIG:9.8" "$rigTmp/feed-run" ; : > "$rigTmp/sends"
( MMDAPP="$rigTmp/feed-run" ; MDAT_SPAWN_PROXY_OWN_FEED=yes ; AgentsEventTrackFeedSend(){ { printf 'BEGIN %s\n' "$( date +%s )" ; cat ; } >> "$rigTmp/sends" ; } ; AgentsEventTrackFeedRun rig-run magic-tester "CRIG:9.8" ) &
rigRunPid=$! ; rigProcNote "$rigRunPid"
rigRunAt="$( date +%s )"
printf '%s\n' '2030-01-01T00:07:01Z TOOL Read path=/run/1 -> ok' | AgentsEventTrackFeedAppend rig-run "$rigTmp/feed-run"
sleep 5
printf '%s\n' '2030-01-01T00:07:06Z TOOL Read path=/run/2 -> ok' | AgentsEventTrackFeedAppend rig-run "$rigTmp/feed-run"
sleep 12
rigRunSends="$( LC_ALL=C grep -c '^BEGIN ' "$rigTmp/sends" )"
rigProcSignal TERM "$rigRunPid" || : ; wait "$rigRunPid" 2> /dev/null || :
rigRunSentAt="$( LC_ALL=C sed -n '/^BEGIN / { s///p ; q ; }' "$rigTmp/sends" )"
rigAssert "the poster holds its first line through the window: one post, both lines, in order" \
	"$rigRunSends:$( LC_ALL=C grep -o '/run/[12]' "$rigTmp/sends" | LC_ALL=C tr '\n' ' ' )" "1:/run/1 /run/2 "
rigAssert "and that post goes no sooner than 7 s after the first line" "$( [ -n "$rigRunSentAt" ] && [ $(( rigRunSentAt - rigRunAt )) -ge 7 ] && printf yes || printf no )" yes
## A TERM that lands while a window is being posted ends the poster after that post, never with a second post of the same window.
mkdir -p "$rigTmp/feed-term/.local/temp" ; : > "$rigTmp/term.posts" ; AgentsEventTrackFeedOpen rig-term "CRIG:9.7" "$rigTmp/feed-term"
( MMDAPP="$rigTmp/feed-term" ; MDAT_SPAWN_PROXY_OWN_FEED=yes
	AgentsEventTrackFeedPost(){
		if [ "$5" = 1 ] && [ -n "$3" ] ; then printf '%s\n' "$3" >> "$rigTmp/term.posts" ; : > "$rigTmp/term.inpost" ; command sleep 3 ; rm -f "$rigTmp/term.inpost" ; return 0 ; fi
		[ "$5" = 1 ] || printf '%s' "$3"
	}
	AgentsEventTrackFeedRun rig-term magic-tester "CRIG:9.7" ) &
rigTermPid=$! ; rigProcNote "$rigTermPid"
printf '%s\n' '2030-01-01T00:07:01Z TOOL Read path=/term/1 -> ok' | AgentsEventTrackFeedAppend rig-term "$rigTmp/feed-term"
rigTermWait=0
while [ ! -f "$rigTmp/term.inpost" ] && [ "$rigTermWait" -lt 200 ] ; do sleep 0.1 ; rigTermWait=$(( rigTermWait + 1 )) ; done
rigProcSignal TERM "$rigTermPid" || : ; wait "$rigTermPid" 2> /dev/null || :
rigAssert "a TERM during a window's post ends the poster after it: the window is posted once" \
	"$( [ "$rigTermWait" -lt 200 ] && printf posting || printf never ):$( LC_ALL=C grep -c -F '/term/1' "$rigTmp/term.posts" )" "posting:1"
## Sourced again, which puts the real send back over the stub above, its op a fake: what the feed hands the post op.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackFeed.include || rigRefuse "the feed library does not load"
cat > "$rigTmp/fake-tools" <<'RIG_FAKE_EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$RIG_ARGS"
cat > /dev/null
RIG_FAKE_EOF
chmod +x "$rigTmp/fake-tools"
agentsEventTrackFeedTools="$rigTmp/fake-tools"
RIG_ARGS="$rigTmp/send.args" ; export RIG_ARGS
AgentsEventTrackFeedPost magic-tester "CRIG:9.9" "$rigFeedIn" rig-sid 1 > /dev/null
rigAssert "every feed post goes to the post op as a new feed post, never an edit" \
	"$( LC_ALL=C grep -c -x -F -e '--intern-op-event-track-post magic-tester CRIG:9.9 --kind feed --session-id rig-sid --from-stdin' "$rigTmp/send.args" ):$( LC_ALL=C grep -c -e '--update' "$rigTmp/send.args" )" 1:0

echo "-- the op posts through the shared Slack call, offline --"
mkdir -p "$rigTmp/bin" "$rigTmp/ws/.local/.agents" "$rigTmp/data" "$rigTmp/home" "$rigTmp/scenario"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\nSLACK_BOT_TOKEN=rig-not-a-token\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
## A Slack-shaped curl: logs calls and bodies; scenario files make it rate-limit or refuse.
cat > "$rigTmp/bin/curl" <<'RIGEOF'
#!/usr/bin/env bash
set -u
cat > /dev/null
rigMethod="no-method" rigBody="" rigHeaders="" rigPrev=""
for rigArg in "$@" ; do
	case "$rigPrev" in -D) rigHeaders="$rigArg" ;; esac
	case "$rigArg" in
		https://slack.com/api/*) rigMethod="${rigArg#https://slack.com/api/}" ;;
		http://*|https://*) rigMethod="url:$rigArg" ;;
		@-) ;;
		@*) rigBody="${rigArg#@}" ;;
	esac
	rigPrev="$rigArg"
done
printf '%s\n' "$rigMethod" >> "$RIG_SCENARIO/calls"
if [ -f "$RIG_SCENARIO/ratelimit-once" ] || { [ -f "$RIG_SCENARIO/ratelimit-call" ] && [ "$(< "$RIG_SCENARIO/ratelimit-call" )" = "$( LC_ALL=C awk 'END { print NR ; }' "$RIG_SCENARIO/calls" )" ] ; } ; then
	rm -f "$RIG_SCENARIO/ratelimit-once"
	[ -z "$rigHeaders" ] || printf 'HTTP/2 429\r\nretry-after: 1\r\n\r\n' > "$rigHeaders"
	printf '{"ok":false,"error":"ratelimited"}\n'
	exit 0
fi
[ -z "$rigHeaders" ] || printf 'HTTP/2 200\r\n\r\n' > "$rigHeaders"
case "$rigMethod" in
	chat.postMessage|chat.update)
		rigKind="text"
		[ -z "$rigBody" ] || ! LC_ALL=C grep -q -F '"blocks":[' "$rigBody" || rigKind="blocks"
		printf '%s\n' "$rigKind" >> "$RIG_SCENARIO/kinds"
		if [ -f "$RIG_SCENARIO/refuse" ] ; then printf '{"ok":false,"error":"channel_not_found"}\n' ; exit 0 ; fi
		if [ "$rigKind" = "blocks" ] && [ -f "$RIG_SCENARIO/refuse-blocks" ] ; then printf '{"ok":false,"error":"invalid_blocks"}\n' ; exit 0 ; fi
		if [ "$rigKind" = "blocks" ] && [ -f "$RIG_SCENARIO/refuse-blocks-pointer" ] ; then
			printf '{"ok":false,"error":"invalid_arguments","response_metadata":{"messages":["[ERROR] unsupported type: container [json-pointer:/blocks/0/type]"]}}\n' ; exit 0
		fi
		if [ "$rigKind" = "text" ] && [ -f "$RIG_SCENARIO/refuse-text" ] ; then printf '{"ok":false,"error":"channel_not_found"}\n' ; exit 0 ; fi
		rigPostNo=0
		[ ! -f "$RIG_SCENARIO/posts" ] || IFS= read -r rigPostNo < "$RIG_SCENARIO/posts" || :
		rigPostNo=$(( rigPostNo + 1 ))
		printf '%s' "$rigPostNo" > "$RIG_SCENARIO/posts"
		[ -z "$rigBody" ] || cp "$rigBody" "$RIG_SCENARIO/post.$rigPostNo"
		printf '{"ok":true,"channel":"CRIGTRACK","ts":"1700000001.%06d","message":{"ts":"1700000001.%06d"}}\n' "$(( 100 + rigPostNo ))" "$(( 100 + rigPostNo ))"
	;;
	*) printf '{"ok":false,"error":"rig_unhandled"}\n' ;;
esac
RIGEOF
chmod +x "$rigTmp/bin/curl"
## The op's sleep is short, not none, so locks still yield; pacing is asserted below with its own clock.
mkdir -p "$rigTmp/opsleep"
printf '%s\n' '#!/usr/bin/env bash' '/bin/sleep 0.05' > "$rigTmp/opsleep/sleep"
chmod +x "$rigTmp/opsleep/sleep"
## The op runs in its own process group, and what it detaches is waited for too, within a bound.
rigOp(){ ## stdin file, op arguments... -- stdout to op.out, stderr to op.err, returns the op status
	local opIn="$1" opGroup="" opWait=0 opRc=0 ; shift
	set -m
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:$rigTmp/opsleep:/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_SESSION_ID=rig-sender-session RIG_SCENARIO="$rigTmp/scenario" RIG_TMP="$rigTmp" RIG_FN="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
			case "$( command -v curl )" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: curl is not the rig fake" >&2 ; exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "$@" < "$opIn" > "$rigTmp/op.out" 2> "$rigTmp/op.err" &
	opGroup=$!
	set +m
	wait "$opGroup" || opRc=$?
	while [ "$opWait" -lt 600 ] && pgrep -g "$opGroup" > /dev/null 2>&1 ; do sleep 0.1 ; opWait=$(( opWait + 1 )) ; done
	[ -n "${rigNoPush:-}" ] || rigPush
	return "$opRc"
}
rigPush(){
	local pushWait=0
	while [ "$pushWait" -lt 600 ] && compgen -G "$rigTmp/ws/.local/agents/event-track-send/*.*/[0-9]*" > /dev/null ; do
		sleep 0.1 ; pushWait=$(( pushWait + 1 ))
	done
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:$rigTmp/opsleep:/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" RIG_SCENARIO="$rigTmp/scenario" RIG_TMP="$rigTmp" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
			case "$( command -v curl )" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: curl is not the rig fake" >&2 ; exit 99 ;; esac
			cd "$MMDAPP" || exit 99
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SessionComms.include || exit 99
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.CommsCache.include || exit 99
			## A post the writer holds back goes in a later pass, so passes repeat until no outbox holds one.
			pushRound=0
			while [ "$pushRound" -lt 60 ] ; do
				AgentsToolsCommsCachePushAll "$( date +%s )"
				pushLeft=""
				for pushOut in "$MMDAPP/.local/cache/comms"/*/*/outbox.pushing.txt "$MMDAPP/.local/cache/comms"/*/*/outbox.messages.txt ; do
					[ ! -s "$pushOut" ] || pushLeft=yes
				done
				[ -n "$pushLeft" ] || break
				/bin/sleep 1 ; pushRound=$(( pushRound + 1 ))
			done
		' >> "$rigTmp/push.out" 2>> "$rigTmp/push.err"
}
rigReset(){ rm -f "$rigTmp/scenario"/* ; rm -rf "$rigTmp/ws/.local/agents/event-track-send" ; }
rigCalls(){ [ -f "$rigTmp/scenario/calls" ] || { printf 0 ; return 0 ; } ; LC_ALL=C grep -c -x -F "$1" "$rigTmp/scenario/calls" || : ; }
rigPostNo(){ ## -> how many posts the fake accepted
	local postsMade=0
	[ ! -f "$rigTmp/scenario/posts" ] || IFS= read -r postsMade < "$rigTmp/scenario/posts" || :
	printf '%s' "$postsMade"
}
rigLog(){ cat "$rigTmp/ws/.local/agents"/comms-slack-send.*.log 2> /dev/null ; }
printf '%s\n' '2030-01-01T00:01:00Z TOOL Read path=/x/the-file.md -> ok 3B/1L 2ms' '2030-01-01T00:01:02Z ROUND n=4 in=1 cache-read=2 cache-write=0 out=3' > "$rigTmp/lines"

rigReset
rigOp "$rigTmp/lines" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin ; rigOpRc=$?
rigAssert "a feed post succeeds"                         "$rigOpRc" 0
rigAssert "one chat.postMessage, no edit, and no addressee lookup" "$( rigCalls chat.postMessage ):$( rigCalls chat.update ):$( rigCalls conversations.info ):$( rigCalls auth.test )" 1:0:0:0
rigAssert "to the event-track channel, top level"        "$( LC_ALL=C rigYes grep -q -F '"channel":"CRIGTRACK","text":"' "$rigTmp/scenario/post.1" ):$( LC_ALL=C rigYes grep -q -F 'thread_ts' "$rigTmp/scenario/post.1" )" yes:no
rigFlat "$rigTmp/scenario/post.1" > "$rigTmp/flat.body"
rigAssert "what was sent is JSON: the channel, a short text that is not empty, the blocks, the metadata" \
	"$( LC_ALL=C grep -c -x -F -e 'channel=CRIGTRACK' -e 'text=magic-tester · 2 lines' -e 'blocks=[1' -e 'metadata.event_type=magic_sender' "$rigTmp/flat.body" ):$( LC_ALL=C grep -c 'NOT-JSON' "$rigTmp/flat.body" )" 4:0
rigAssert "its blocks are the box: the member's title, one date under it, then one line per operation in a section" \
	"$( rigBoxes "$rigTmp/scenario/post.1" | LC_ALL=C tr '\n' '|' )" \
	'BOX [bust_in_silhouette] magic-tester | <!date^1893456060^{date_short_pretty} at {time}|2030-01-01 00:01 UTC>|📖 Read `the-file.md` → 3 B|🧠 round 4 · in 1 · cache 2 · out 3|'
rigAssert "the box sent is the approved structure, leaf by leaf" \
	"$( LC_ALL=C awk '/^blocks\./ && $0 !~ /=[{[][0-9]+$/ { printf "%s|", $0 ; }' "$rigTmp/flat.body" )" \
	'blocks.0.type=container|blocks.0.width=full|blocks.0.rich_text_title.type=rich_text|blocks.0.rich_text_title.elements.0.type=rich_text_section|blocks.0.rich_text_title.elements.0.elements.0.type=emoji|blocks.0.rich_text_title.elements.0.elements.0.name=bust_in_silhouette|blocks.0.rich_text_title.elements.0.elements.1.type=text|blocks.0.rich_text_title.elements.0.elements.1.text= magic-tester|blocks.0.subtitle.type=mrkdwn|blocks.0.subtitle.text=<!date^1893456060^{date_short_pretty} at {time}|2030-01-01 00:01 UTC>|blocks.0.child_blocks.0.type=section|blocks.0.child_blocks.0.text.type=mrkdwn|blocks.0.child_blocks.0.text.text=📖 Read `the-file.md` → 3 B\n🧠 round 4 · in 1 · cache 2 · out 3|'
rigAssert "nothing but the box: no block outside one, no odd child, no divider, no quote bar, no empty line" "$( rigShape "$rigTmp/scenario/post.1" )" 0:0:0:0:0
rigAssert "one post, and it carried blocks" "$( LC_ALL=C tr '\n' ' ' < "$rigTmp/scenario/kinds" )" 'blocks '
rigAssert "no code fence, no raw line, no @here and no addressee line" \
	"$( LC_ALL=C grep -c -e '```' -e 'TOOL Read' -e '@here' -e '\\n→' "$rigTmp/scenario/post.1" )" 0
rigAssert "the sender is named in its metadata, with the kind and the session the post belongs to" "$( LC_ALL=C rigYes grep -q -F '"metadata":{"event_type":"magic_sender","event_payload":{"sender":"magic-tester","tracking":"feed","session":"abcdef01-2345"}}' "$rigTmp/scenario/post.1" )" yes
rigAssert "the post is reported as the member send reports one" "$( LC_ALL=C grep -c -e '^SENT_MESSAGE_CHANNEL=CRIGTRACK$' -e '^SENT_MESSAGE_TS=1700000001.000101$' "$rigTmp/op.err" )" 2
rigAssert "one ok line in the monthly send log, as the bot" "$( rigLog | LC_ALL=C awk -F'\t' '$2 == "magic-tester" && $3 == "event-track" && $4 == "CRIGTRACK" && $5 == "bot" && $6 == "ok" && $8 == "rig-sender-session" { matchCount++ ; } END { print matchCount + 0 ; }' )" 1

echo "-- a long post to a conversation threads its later parts under the first, in order --"
rigReset
rigOp "$rigTmp/lines.many" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin ; rigOpRc=$?
rigPosts="$( rigPostNo )"
rigAssert "several posts, each with its blocks, no edit" "$rigOpRc:$rigPosts:$( LC_ALL=C tr '\n' ' ' < "$rigTmp/scenario/kinds" ):$( rigCalls chat.update )" '0:5:blocks blocks blocks blocks blocks :0'
rigAssert "none over Slack's 50 blocks, a box's children counted too" \
	"$( for rigPartNo in $( [ "$rigPosts" -le 0 ] || seq 1 "$rigPosts" ) ; do printf '%s ' "$( rigFlat "$rigTmp/scenario/post.$rigPartNo" | LC_ALL=C grep -c -E '^blocks\.[0-9]+(\.child_blocks\.[0-9]+)?\.type=' )" ; done )" '50 50 50 50 40 '
rigAssert "the first opens the thread, every later one is in it" \
	"$( LC_ALL=C rigYes grep -q -F 'thread_ts' "$rigTmp/scenario/post.1" ):$( LC_ALL=C grep -l -F '"thread_ts":"1700000001.000101"' "$rigTmp/scenario"/post.[0-9]* | LC_ALL=C awk 'END { print NR ; }' )" "no:$(( rigPosts - 1 ))"
rigOrder(){ for rigPartNo in $( [ "$1" -le 0 ] || seq 1 "$1" ) ; do LC_ALL=C grep -o 'file-number-[0-9]*' "$rigTmp/scenario/post.$rigPartNo" ; done | LC_ALL=C awk '{ sub( /^file-number-0*/, "" ) ; printf "%s ", $0 ; }' ; }
rigAssert "every operation posted once, in order"        "$( rigOrder "$rigPosts" )" "$( seq 1 "$rigManyCount" | LC_ALL=C tr '\n' ' ' )"
rigAssert "only the first post is reported as the one sent, the thread's root" \
	"$( LC_ALL=C grep -c -e '^SENT_MESSAGE_TS=' "$rigTmp/op.err" ):$( LC_ALL=C grep -c -x -e 'SENT_MESSAGE_TS=1700000001.000101' "$rigTmp/op.err" ):$( LC_ALL=C grep -c -e '^EVENT_TRACK_POST=CRIGTRACK:' "$rigTmp/op.out" )" 1:1:5

echo "-- a rate limit is waited out by the shared call, and the order holds --"
rigReset
: > "$rigTmp/scenario/ratelimit-once"
rigOp "$rigTmp/lines" --intern-op-event-track-post magic-tester event-track --kind feed --from-stdin ; rigOpRc=$?
rigAssert "two calls, one post"                          "$rigOpRc:$( rigCalls chat.postMessage ):$( rigPostNo )" 0:2:1
rigAssert "the wait was said"                            "$( LC_ALL=C grep -c 'waiting 1s as Retry-After asks' "$rigTmp/op.err" )" 1
rigReset
printf '3' > "$rigTmp/scenario/ratelimit-call"
rigOp "$rigTmp/lines.many" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin ; rigOpRc=$?
rigPosts="$( rigPostNo )"
rigAssert "a part held back by Retry-After is posted once it may, the parts still in order" \
	"$rigOpRc:$( LC_ALL=C grep -c 'waiting 1s as Retry-After asks' "$rigTmp/op.err" ):$( rigOrder "$rigPosts" )" "0:1:$( seq 1 "$rigManyCount" | LC_ALL=C tr '\n' ' ' )"

echo "-- into a thread; and no post is ever edited: the op has no edit option --"
rigReset
rigOp /dev/null --intern-op-event-track-post magic-tester CRIGTRACK:1699999999.000001 --kind end --session-id abcdef01-2345 --field outcome=succeeded ; rigOpRc=$?
rigAssert "a post into a thread names it"                "$rigOpRc:$( LC_ALL=C rigYes grep -q -F '"thread_ts":"1699999999.000001"' "$rigTmp/scenario/post.1" )" 0:yes
rigReset
rigOp /dev/null --intern-op-event-track-post magic-tester CRIGTRACK:1699999999.000001 --kind start --session-id abcdef01-2345 --field cli=rig-cli --update ; rigOpRc=$?
rigAssert "--update is refused as an unknown option, and no Slack call is made" \
	"$rigOpRc:$( LC_ALL=C grep -c -F 'invalid option: --update' "$rigTmp/op.err" ):$( [ -s "$rigTmp/scenario/calls" ] && printf called || printf none )" 1:1:none
rigAssert "no tracking-post path in sh-lib calls chat.update or passes --update" \
	"$( LC_ALL=C grep -l -e 'chat\.update' -e 'event-track-post.*--update' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InternOpEventTrackPost.include "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackPost.include "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InternOpAgentSpawnProxy.include "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackFeed.include | LC_ALL=C awk 'END { print NR ; }' ):$( LC_ALL=C grep -l -e . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InternOpEventTrackPost.include "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackPost.include "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.InternOpAgentSpawnProxy.include "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackFeed.include | LC_ALL=C awk 'END { print NR ; }' )" 0:4

echo "-- a refused post fails, said and logged --"
rigReset
: > "$rigTmp/scenario/refuse"
rigLogBefore="$( rigLog | LC_ALL=C awk 'END { print NR ; }' )"
rigOp "$rigTmp/lines" --intern-op-event-track-post magic-tester event-track --kind feed --from-stdin ; rigOpRc=$?
rigAssert "the op fails with one ERROR line"             "$rigOpRc:$( LC_ALL=C grep -c '^⛔ ERROR: .*--intern-op-event-track-post: the feed post, part 1 of 1, was not posted' "$rigTmp/op.err" )" 1:1
rigAssert "and logs it failed"                           "$( rigLog | LC_ALL=C awk -F'\t' -v logFrom="$rigLogBefore" 'NR > logFrom && $6 == "failed" { matchCount++ ; } END { print matchCount + 0 ; }' )" 1
rigAssert "a refusal that is not about the blocks is not sent again as text" \
	"$( LC_ALL=C tr '\n' ' ' < "$rigTmp/scenario/kinds" ):$( LC_ALL=C grep -c 'Slack refused the blocks' "$rigTmp/op.err" )" 'blocks :0'

echo "-- a post whose blocks Slack refuses goes once more as plain text, with a warning: nothing is lost --"
rigReset
: > "$rigTmp/scenario/refuse-blocks"
rigLogBefore="$( rigLog | LC_ALL=C awk 'END { print NR ; }' )"
rigOp "$rigTmp/lines" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin ; rigOpRc=$?
rigAssert "the op succeeds: the blocks once, refused, then the same post once as text" \
	"$rigOpRc:$( LC_ALL=C tr '\n' ' ' < "$rigTmp/scenario/kinds" ):$( rigPostNo )" '0:blocks text :1'
rigFlat "$rigTmp/scenario/post.1" > "$rigTmp/flat.body"
rigAssert "the text sent is the plain-text rendering: the member's header with its span, then one line per operation, and no blocks" \
	"$( LC_ALL=C grep -c -x -F 'text=👤 *magic-tester* · <!date^1893456060^{time_secs}|00:01:00 UTC>–<!date^1893456062^{time_secs}|00:01:02 UTC>\n📖 Read `the-file.md` → 3 B\n🧠 round 4 · in 1 · cache 2 · out 3' "$rigTmp/flat.body" ):$( LC_ALL=C grep -c -e '^blocks' "$rigTmp/flat.body" ):$( LC_ALL=C grep -c -x -F 'channel=CRIGTRACK' "$rigTmp/flat.body" )" 1:0:1
rigAssert "a warning says so, naming the post and Slack's error" \
	"$( LC_ALL=C grep -c '^⚠️ WARNING: .*--intern-op-event-track-post: Slack refused the blocks of the feed post, part 1 of 1 (invalid_blocks), so it goes as plain text instead' "$rigTmp/op.err" ):$( LC_ALL=C grep -c '⛔ ERROR: .*--intern-op-event-track-post' "$rigTmp/op.err" )" 1:0
rigAssert "the post is reported and logged as sent, as text" \
	"$( LC_ALL=C grep -c -x -e 'SENT_MESSAGE_TS=1700000001.000101' "$rigTmp/op.err" ):$( rigLog | LC_ALL=C awk -F'\t' -v logFrom="$rigLogBefore" 'NR > logFrom && $6 == "ok" && index( $7, "posted as text" ) > 0 { matchCount++ ; } NR > logFrom && $6 == "failed" { failedCount++ ; } END { print matchCount + 0 ":" failedCount + 0 ; }' )" 1:1:0
rigAssert "the log row says which part of how many it was, and how many lines the window held" \
	"$( rigLog | LC_ALL=C awk -F'\t' -v logFrom="$rigLogBefore" 'NR > logFrom && $6 == "ok" && index( $7, " part 1 of 1 lines=2 ts=" ) > 0 { matchCount++ ; } END { print matchCount + 0 ; }' )" 1
rigReset
: > "$rigTmp/scenario/refuse-blocks"
rigOp "$rigTmp/lines.long" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin ; rigOpRc=$?
rigPosts="$( rigPostNo )"
rigAssert "a long post refused: its blocks tried once, then every plain-text part of it, none with blocks" \
	"$rigOpRc:$( LC_ALL=C sort "$rigTmp/scenario/kinds" | LC_ALL=C uniq -c | LC_ALL=C awk '{ printf "%s=%s ", $2, $1 ; }' ):$( [ "$rigPosts" -gt 2 ] && printf several || printf few ):$( LC_ALL=C head -1 "$rigTmp/scenario/kinds" )" "0:blocks=1 text=$rigPosts :several:blocks"
rigAssert "nothing is lost: every operation posted once, in order" "$( rigOrder "$rigPosts" )" "$( seq 1 "$rigLongCount" | LC_ALL=C tr '\n' ' ' )"
rigAssert "the first part opens the thread, every later one is in it, and one warning covers the post" \
	"$( LC_ALL=C rigYes grep -q -F 'thread_ts' "$rigTmp/scenario/post.1" ):$( LC_ALL=C grep -l -F '"thread_ts":"1700000001.000101"' "$rigTmp/scenario"/post.[0-9]* | LC_ALL=C awk 'END { print NR ; }' ):$( LC_ALL=C grep -c 'Slack refused the blocks' "$rigTmp/op.err" ):$( LC_ALL=C grep -c -e '^SENT_MESSAGE_TS=' "$rigTmp/op.err" )" "no:$(( rigPosts - 1 )):1:1"
rigReset
: > "$rigTmp/scenario/refuse-blocks-pointer"
rigOp "$rigTmp/lines" --intern-op-event-track-post magic-tester event-track --kind feed --from-stdin ; rigOpRc=$?
rigAssert "any block error: one that only points into the blocks goes as text too" \
	"$rigOpRc:$( LC_ALL=C tr '\n' ' ' < "$rigTmp/scenario/kinds" ):$( LC_ALL=C grep -c 'Slack refused the blocks of the feed post, part 1 of 1 (invalid_arguments)' "$rigTmp/op.err" )" '0:blocks text :1'
rigReset
: > "$rigTmp/scenario/refuse-blocks" ; : > "$rigTmp/scenario/refuse-text"
rigOp "$rigTmp/lines" --intern-op-event-track-post magic-tester event-track --kind feed --from-stdin ; rigOpRc=$?
rigAssert "the text refused as well: the op fails, said, after the one further try" \
	"$rigOpRc:$( LC_ALL=C tr '\n' ' ' < "$rigTmp/scenario/kinds" ):$( LC_ALL=C grep -c '^⛔ ERROR: .*--intern-op-event-track-post: the feed post, part 1 of 1, was not posted' "$rigTmp/op.err" )" '1:blocks text :1'

echo "-- one collector for every post into a thread: in order, one message per 7 s, a burst collected up to Slack's limit --"

## The channel outbox, driven with this check's own clock and sender, so pacing is exact with no waiting.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackSend.include || rigRefuse "the send library does not load"
rigOutBox(){ ## channel
	MMDAPP="$rigTmp/ws" AgentsToolsEventTrackSendDir "$1"
}
rigOutRecord(){ ## channel, member, kind, lines file, fields line (may be empty) -- the record's name
	local outCh="$1" outField="${5:-}" outBox="" outFields="" outRec=""
	outBox="$( rigOutBox "$outCh" )" || return 1
	mkdir -p "$rigTmp/outbox.src"
	outFields="$rigTmp/outbox.src/fields"
	: > "$outFields"
	## As the post op writes them: name=value, each ended by a NUL.
	[ -z "$outField" ] || printf '%s\0' "$outField" > "$outFields"
	outRec="$( MMDAPP="$rigTmp/ws" AgentsToolsEventTrackSendAppend "$outBox" "$2" "$3" "abcdef01-2345" event-track "$outCh" "" "$outFields" "$4" )" || :
	printf '%s' "${outRec##*/}"
}
## This check's sender records each send's moment, line count and lines.
rigOutSender(){ ## record dir
	printf 'SEND %s %s %s %s\n' "${1##*/}" "$(< "$rigTmp/outbox.clock" )" "$( LC_ALL=C awk 'END { print NR + 0 ; }' "$1/lines" )" "$( LC_ALL=C awk 'NR == 1 { print ; exit ; }' "$1/lines" )" >> "$rigTmp/outbox.sends"
	LC_ALL=C awk '{ print "  | " $0 ; }' "$1/lines" >> "$rigTmp/outbox.sends"
	local outAlso
	for outAlso in "$1"/also/[0-9]* ; do
		[ -f "$outAlso/lines" ] || continue
		LC_ALL=C awk '{ print "  | " $0 ; }' "$outAlso/lines" >> "$rigTmp/outbox.sends"
	done
	return 0
}
## Runs a command on this check's own clock: date reads it, sleep moves it on.
rigOutOnClock()( ## command, arguments...
	date(){ cat "$rigTmp/outbox.clock" ; }
	sleep(){ printf '%s\n' "$(( $(< "$rigTmp/outbox.clock" ) + ${1:-0} ))" > "$rigTmp/outbox.clock" ; }
	"$@"
)
printf '1000\n' > "$rigTmp/outbox.clock"
: > "$rigTmp/outbox.sends"
mkdir -p "$rigTmp/outbox.src"
printf 'line one\n' > "$rigTmp/outbox.src/a"
printf 'line two\n' > "$rigTmp/outbox.src/b"
printf 'line three\n' > "$rigTmp/outbox.src/c"
printf 'line four\n' > "$rigTmp/outbox.src/d"
rm -rf "$( rigOutBox C0RIGOUT )"
rigOutRec1="$( rigOutOnClock rigOutRecord C0RIGOUT magic-tester feed "$rigTmp/outbox.src/a" )"
rigOutRec2="$( rigOutOnClock rigOutRecord C0RIGOUT magic-tester feed "$rigTmp/outbox.src/b" )"
rigOutRec3="$( rigOutOnClock rigOutRecord C0RIGOUT magic-tester notice "$rigTmp/outbox.src/c" )"
rigOutRec4="$( rigOutOnClock rigOutRecord C0RIGOUT magic-tester feed "$rigTmp/outbox.src/d" )"
MMDAPP="$rigTmp/ws" rigOutOnClock AgentsToolsEventTrackSendDrain "$( rigOutBox C0RIGOUT )" rigOutSender
rigAssert "four posts queued, numbered in the order they were made" "$rigOutRec1:$rigOutRec2:$rigOutRec3:$rigOutRec4" '0000001:0000002:0000003:0000004'
rigAssert "everything queued for the thread is collected into one post behind its lead, immediate posts included: the two feed lines joined in the lead" \
	"$( LC_ALL=C awk '/^SEND / { printf "%s ", $2 ; }' "$rigTmp/outbox.sends" ):$( LC_ALL=C awk '/^SEND / { printf "%s ", $4 ; }' "$rigTmp/outbox.sends" )" '0000001 :2 '
rigAssert "nothing jumps the queue: the notice queued third travels third, the feed line queued after it last" \
	"$(< "$( rigOutBox C0RIGOUT )/done/0000001/group" )" '0000001 0000002 0000003 0000004'
rigAssert "every line queued is posted once, in the order it was queued, nothing lost or reordered" \
	"$( LC_ALL=C awk '/^  \| / { sub( /^  \| /, "" ) ; printf "%s ", $0 ; }' "$rigTmp/outbox.sends" )" 'line one line two line three line four '
rigAssert "one message, the first, goes at once -- a feed post pulls nothing in behind it" "$( LC_ALL=C awk '/^SEND / { printf "%s ", $3 ; }' "$rigTmp/outbox.sends" )" '1000 '
rigAssert "the records collected into one post share its outcome: later arrival, same post" \
	"$(< "$( rigOutBox C0RIGOUT )/done/0000001/group" ):$(< "$( rigOutBox C0RIGOUT )/done/0000002/group" ):$( [ "$(< "$( rigOutBox C0RIGOUT )/done/0000001/out" )" = "$(< "$( rigOutBox C0RIGOUT )/done/0000002/out" )" ] && printf same || printf other )" \
	"0000001 0000002 0000003 0000004:0000001 0000002 0000003 0000004:same"
printf '2000\n' > "$rigTmp/outbox.clock"
: > "$rigTmp/outbox.sends"
rigOutRecord C0RIGOUT magic-tester feed "$rigTmp/outbox.src/a" 'what=one' > /dev/null
rigOutRecord C0RIGOUT magic-tester feed "$rigTmp/outbox.src/b" 'what=two' > /dev/null
MMDAPP="$rigTmp/ws" rigOutOnClock AgentsToolsEventTrackSendDrain "$( rigOutBox C0RIGOUT )" rigOutSender
rigAssert "posts with fields of their own are collected into one message too: the lead and the one behind it, in order, at the pace of the window before" \
	"$( LC_ALL=C awk '/^SEND / { printf "%s ", $2 ; }' "$rigTmp/outbox.sends" ):$( LC_ALL=C awk '/^  \| / { sub( /^  \| /, "" ) ; printf "%s ", $0 ; }' "$rigTmp/outbox.sends" ):$( LC_ALL=C awk '/^SEND / { printf "%s ", $3 ; }' "$rigTmp/outbox.sends" ):$(< "$( rigOutBox C0RIGOUT )/done/0000006/group" )" '0000005 :line one line two :2000 :0000005 0000006'
## A drain always ends. Run in the background with a bound: ended, or still running (then stopped here, every process of it).
rigOutDrainBounded(){ ## channel, sender, seconds -- ended or running
	local boundPid boundLeft="$3"
	MMDAPP="$rigTmp/ws" rigOutOnClock AgentsToolsEventTrackSendDrain "$( rigOutBox "$1" )" "$2" > /dev/null 2>&1 &
	boundPid=$! ; rigProcNote "$boundPid"
	while kill -0 "$boundPid" 2> /dev/null && [ "$boundLeft" -gt 0 ] ; do command sleep 1 ; boundLeft=$(( boundLeft - 1 )) ; done
	if kill -0 "$boundPid" 2> /dev/null ; then
		## the drain and what it runs, a cat that appends to the file it reads among them
		rigProcSignalWithChildren KILL "$boundPid" || :
		printf running
	else
		printf ended
	fi
}
## The same record twice -- a second name for it, a link -- is never merged into itself: the drain ends, the record sent once.
printf '3000\n' > "$rigTmp/outbox.clock" ; : > "$rigTmp/outbox.sends"
rm -rf "$( rigOutBox C0RIGSELF )"
ln -s "$( rigOutBox C0RIGSELF )/$( rigOutRecord C0RIGSELF magic-tester feed "$rigTmp/outbox.src/a" )" "$( rigOutBox C0RIGSELF )/0000002"
rigAssert "a drain with the same record twice ends, sends it once, and the record's lines stay as queued" \
	"$( rigOutDrainBounded C0RIGSELF rigOutSender 10 ):$( LC_ALL=C awk '/^SEND / { printf "%s ", $2 ; }' "$rigTmp/outbox.sends" ):$( LC_ALL=C grep -c '^SEND ' "$rigTmp/outbox.sends" ):$( pgrep -f 'event-track-send/C0RIGSELF/' > /dev/null && printf left || printf none )" \
	"ended:0000001 :1:none"
printf '4000\n' > "$rigTmp/outbox.clock" ; : > "$rigTmp/outbox.sends"
rm -rf "$( rigOutBox C0RIGGONE )"
rigOutRecord C0RIGGONE magic-tester feed "$rigTmp/outbox.src/a" > /dev/null
rigOutRecord C0RIGGONE magic-tester notice "$rigTmp/outbox.src/b" > /dev/null
rigOutGoneSender(){ rigOutSender "$1" ; rm -rf "$( rigOutBox C0RIGGONE )" ; return 0 ; }
rigAssert "an outbox removed mid-drain ends its drain, and leaves no process running" \
	"$( rigOutDrainBounded C0RIGGONE rigOutGoneSender 10 ):$( LC_ALL=C awk '/^SEND / { printf "%s ", $2 ; }' "$rigTmp/outbox.sends" ):$( pgrep -f 'event-track-send/C0RIGGONE/' > /dev/null && printf left || printf none )" \
	"ended:0000001 :none"

## A thread post goes through the outboxes; only a root post goes direct, since its ts opens the thread.
rigReset ; rm -rf "$rigTmp/ws/.local/cache/comms"
rigNoPush=yes rigOp /dev/null --intern-op-event-track-post magic-tester CRIGTRACK:1699999999.000001 --kind end --session-id abcdef01-2345 --field outcome=succeeded ; rigOpRc=$?
rigAssert "a post into a thread: drained through its thread's outbox, handed to the comms outbox, no Slack call of the op's own, and posted in its thread by the push" \
	"$rigOpRc:$( find "$rigTmp/ws/.local/agents/event-track-send/CRIGTRACK.1699999999.000001/done" -mindepth 1 -maxdepth 1 ! -name '.*' 2> /dev/null | LC_ALL=C awk 'END { print NR ; }' ):$( cat "$rigTmp/ws/.local/cache/comms"/*/*/outbox.messages.txt 2> /dev/null | LC_ALL=C grep -c -F '"thread_ts":"1699999999.000001"' ):$( rigCalls chat.postMessage ):$( rigPush ; rigCalls chat.postMessage ):$( LC_ALL=C rigYes grep -q -F '"thread_ts":"1699999999.000001"' "$rigTmp/scenario/post.1" )" \
	"0:1:1:0:1:yes"
rigReset ; rm -rf "$rigTmp/ws/.local/cache/comms"
rigNoPush=yes rigOp "$rigTmp/lines" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin ; rigOpRc=$?
rigAssert "a root post: posted by the op itself, its ts read back at once, and nothing handed to the comms outbox" \
	"$rigOpRc:$( rigCalls chat.postMessage ):$( LC_ALL=C grep -c -x -F 'SENT_MESSAGE_TS=1700000001.000101' "$rigTmp/op.err" ):$( cat "$rigTmp/ws/.local/cache/comms"/*/*/outbox.messages.txt 2> /dev/null | LC_ALL=C awk 'END { print NR ; }' )" \
	"0:1:1:0"
rigAssert "the window is 7 s, fixed in code, and nothing configures it" \
	"$( LC_ALL=C grep -c 'agentsEventTrackSendPaceSeconds=7' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackSend.include ):$( LC_ALL=C grep -r -l -e 'MDAT_EVENT_TRACK_PACE' -e 'EVENT_TRACK_PACE_SECONDS' "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib" | LC_ALL=C awk 'END { print NR ; }' )" 1:0

## Immediate posts collect over the lead's 7 s window, feed posts do not; measured on the real clock.
rigReset
rigQuietReal(){ ## stdin file, op arguments... -- the op on the real clock, none of the short sleep
	local quietIn="$1" ; shift
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_SESSION_ID=rig-sender-session RIG_SCENARIO="$rigTmp/scenario" RIG_TMP="$rigTmp" RIG_FN="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
			case "$( command -v curl )" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: curl is not the rig fake" >&2 ; exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "$@" < "$quietIn" > "$rigTmp/op.out" 2> "$rigTmp/op.err"
}
printf '%s\n' '2030-01-01T05:00:00Z TOOL Read path=/a/quiet/one.md -> ok 1B/1L 1ms' > "$rigTmp/quiet.one"
printf '%s\n' '2030-01-01T05:00:01Z TOOL Read path=/a/quiet/two.md -> ok 1B/1L 1ms' > "$rigTmp/quiet.two"
rigQuietAt="$( date +%s )"
rigQuietReal "$rigTmp/quiet.one" --intern-op-event-track-post magic-tester event-track --kind notice --from-stdin &
sleep 0.5
rigQuietReal "$rigTmp/quiet.two" --intern-op-event-track-post magic-tester event-track --kind activity --from-stdin &
wait
rigAssert "two immediate posts queued half a second apart on a quiet channel: one message" \
	"$( rigPostNo )" 1
rigAssert "and it carries both, having waited the window from the first one's arrival" \
	"$( [ $(( $( date +%s ) - rigQuietAt )) -ge 7 ] && printf yes || printf no ):$( LC_ALL=C rigYes grep -q -F 'quiet/one.md' "$rigTmp/scenario/post.1" ):$( LC_ALL=C rigYes grep -q -F 'quiet/two.md' "$rigTmp/scenario/post.1" )" yes:yes:yes
rigReset
rigQuietReal "$rigTmp/quiet.one" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin &
sleep 0.5
rigQuietReal "$rigTmp/quiet.two" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin &
wait
rigAssert "two feed posts of one quiet channel stay two posts: a feed post pulls nothing in behind it" \
	"$( rigPostNo ):$( LC_ALL=C rigYes grep -q -F 'quiet/two.md' "$rigTmp/scenario/post.1" ):$( LC_ALL=C rigYes grep -q -F 'quiet/two.md' "$rigTmp/scenario/post.2" )" 2:no:yes
rigReset
rigOp "$rigTmp/lines" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin ; rigOpRc=$?
rigAssert "an op's post lands in its channel's outbox and notes the window it may go in" \
	"$rigOpRc:$( find "$rigTmp/ws/.local/agents/event-track-send/CRIGTRACK" -mindepth 1 -maxdepth 1 2> /dev/null | LC_ALL=C grep -c -E '/(next|last-send)$' )" "0:2"

rigReset
rigOutBurst(){ ## marker letter -> its lines: a member's box, then the run's, so a post reaches Slack's block limit
	LC_ALL=C awk -v partName="$1" 'BEGIN { for ( lineNo = 1 ; lineNo <= 20 ; lineNo++ ) {
		printf "2030-01-01T04:%02d:%02dZ TOOL Read path=/a/collect/part-%s-%03d.md -> ok 10B/1L 1ms\n", int( lineNo / 60 ), lineNo % 60, partName, lineNo ;
		printf "2030-01-01T04:%02d:%02dZ VERDICT item=rev-%s-%03d by=magic-tester text=\"accepted\"\n", int( lineNo / 60 ), lineNo % 60, partName, lineNo ;
	} ; }'
}
rigOutBurst A > "$rigTmp/outbox.big-a"
rigOutBurst B > "$rigTmp/outbox.big-b"
rigOutRecord CRIGTRACK magic-tester feed "$rigTmp/outbox.big-a" > /dev/null
rigLogBefore="$( rigLog | LC_ALL=C awk 'END { print NR ; }' )"
rigOp "$rigTmp/outbox.big-b" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin ; rigOpRc=$?
rigOutPosts="$( rigPostNo )"
rigAssert "the queued burst and the op's own are collected into one stream, cut at Slack's limit into several posts" \
	"$rigOpRc:$( [ "$rigOutPosts" -gt 1 ] && printf several || printf one ):$( LC_ALL=C grep -c -x 'blocks' "$rigTmp/scenario/kinds" )" "0:several:$rigOutPosts"
rigAssert "nothing is lost or reordered: the queued burst's lines first, then the op's, each once, in order" \
	"$( for rigCollectNo in $( [ "$rigOutPosts" -le 0 ] || seq 1 "$rigOutPosts" ) ; do LC_ALL=C grep -o -E '(part|rev)-[AB]-[0-9]+' "$rigTmp/scenario/post.$rigCollectNo" | LC_ALL=C awk '! markerSeen[$0]++' ; done | LC_ALL=C tr '\n' ' ' )" \
	"$( LC_ALL=C awk 'BEGIN { for ( partNo = 1 ; partNo <= 2 ; partNo++ ) { partName = ( partNo == 1 ? "A" : "B" ) ; for ( lineNo = 1 ; lineNo <= 20 ; lineNo++ ) { printf "part-%s-%03d rev-%s-%03d ", partName, lineNo, partName, lineNo ; } ; } ; }' )"
rigAssert "every post of the collected stream still names the member it is about in its text and boxes" \
	"$( LC_ALL=C grep -h -c -F '"sender":"magic-tester"' "$rigTmp/scenario"/post.[0-9]* | LC_ALL=C awk '! countSeen[$0]++ { printf "%s ", $0 ; }' ):$( LC_ALL=C grep -h -c -F 'magic-tester' "$rigTmp/scenario"/post.[0-9]* | LC_ALL=C awk '{ namedWord = ( $1 >= 1 ? "named" : "missing" ) ; if ( ! wordSeen[namedWord]++ ) { printf "%s ", namedWord ; } ; }' )" "1 :named "
rigAssert "and the sender is the bot, as every tracking post's is" \
	"$( rigLog | LC_ALL=C awk -F'\t' -v logFrom="$rigLogBefore" 'NR > logFrom && $6 == "ok" { if ( $5 == "bot" ) { botCount++ ; } else { otherCount++ ; } ; } END { print botCount + 0 ":" otherCount + 0 ; }' )" "$rigOutPosts:0"
rigReset
printf '2030-01-01T04:00:01Z TOOL Read path=/a/collect/part-S-001.md -> ok 10B/1L 1ms\n' > "$rigTmp/outbox.small"
rigOutRecord CRIGTRACK magic-developer notice "$rigTmp/outbox.src/c" 'what=refused-one' > /dev/null
rigLogBefore="$( rigLog | LC_ALL=C awk 'END { print NR ; }' )"
rigOp "$rigTmp/outbox.small" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin ; rigOpRc=$?
rigAssert "a notice with fields queued by one member and a feed line posted by another go as one message" \
	"$rigOpRc:$( rigPostNo )" "0:1"
rigAssert "both members are named in it, the one queued first before the other" \
	"$( LC_ALL=C awk '{ developerAt = index( $0, "magic-developer" ) ; testerAt = index( $0, "magic-tester" ) ; if ( developerAt ) { developerLines++ ; } ; if ( testerAt ) { testerLines++ ; } ; orderWord = ( developerAt > 0 && testerAt > developerAt ? "in-order" : "out-of-order" ) ; } END { print developerLines + 0 ":" testerLines + 0 ":" orderWord ; }' "$rigTmp/scenario/post.1" )" "1:1:in-order"
rigAssert "the sender is the bot, and the post is logged once as sent" \
	"$( rigLog | LC_ALL=C awk -F'\t' -v logFrom="$rigLogBefore" 'NR > logFrom && $6 == "ok" && $5 == "bot" { matchCount++ ; } END { print matchCount + 0 ; }' )" "1"
echo "-- a spawn announces itself once, resolved first; what comes later is a reply --"

## A stand-in console: the vintage guard's strings, then a launch on RIG_LAUNCH_CLI.
printf '%s\n' '#!/usr/bin/env bash' \
	'## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli) stand-in: launches RIG_LAUNCH_CLI.' \
	'cat > /dev/null' \
	'printf "%s\n" "${RIG_LAUNCH_CLI:-rig-cli}" > "$MDAT_SPAWN_LAUNCH_MARKER"' \
	'printf "📦 SubagentHandback\n"' > "$rigTmp/ws/DistroAgentsConsole.sh"
chmod +x "$rigTmp/ws/DistroAgentsConsole.sh"
printf 'RIG-SPAWN-BRIEF\n' > "$rigTmp/spawn.brief"
## No magic-team conversation, so a join opens no session thread: this checks tracking posts alone.
LC_ALL=C grep -v '^SLACK_CHANNEL_MAGIC_TEAM=' "$rigTmp/ws/.local/.agents/magic-team.agent.env" > "$rigTmp/agent.env.base"
## rigSpawn is a lone spawn, or a child joining a session; rigSpawnMember and rigSpawnArgs vary it.
rigSpawnArgs=( --dispatch-doc:none )
rigSpawn(){ ## the CLI the stand-in launches[, parent spawn id, session id] -- stdout to op.out, stderr to op.err, returns the spawn status
	local spawnThreadArg="--session-thread:event-track" spawnRc=0
	[ -z "${3:-}" ] || spawnThreadArg=""
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:$rigTmp/opsleep:/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" RIG_SCENARIO="$rigTmp/scenario" RIG_TMP="$rigTmp" RIG_FN="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" RIG_LAUNCH_CLI="$1" \
		RIG_THREAD_ARG="$spawnThreadArg" RIG_MEMBER="${rigSpawnMember:-magic-tester}" ${2:+"MDAT_SPAWN_SESSION_ID=$2"} ${3:+"MDAT_SESSION_ID=$3"} \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MDAT_DATA_ROOT outside the rig tree" >&2 ; exit 99 ;; esac
			case "$( command -v curl )" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: curl is not the rig fake" >&2 ; exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" --intern-op-agent-spawn-proxy "$RIG_MEMBER" "$@" --wait ${RIG_THREAD_ARG:+"$RIG_THREAD_ARG"} --context rig-spawn-track
		' rig ${rigSpawnArgs[@]+"${rigSpawnArgs[@]}"} < "$rigTmp/spawn.brief" > "$rigTmp/op.out" 2> "$rigTmp/op.err" || spawnRc=$?
	rigPush
	return "$spawnRc"
}
rigPostsMade(){
	local madeNo=1 madeTotal madeThread
	madeTotal="$( rigPostNo )"
	while [ "$madeNo" -le "$madeTotal" ] ; do
		madeThread="$( LC_ALL=C sed -n '/.*"thread_ts":"\([0-9.]*\)".*/ { s//\1/p ; q ; }' "$rigTmp/scenario/post.$madeNo" )"
		printf '%s %s %s\n' "$madeNo" "${madeThread:-root}" \
			"$( LC_ALL=C grep -o -e '🚀 session start' -e '▶️ run start' -e '⚠️ notice' -e '🏁 run end' -e '📦 handback' -e '🚫 refusal' -e '✅ permission granted' -e '📋 board housekeeping' "$rigTmp/scenario/post.$madeNo" | LC_ALL=C awk 'NR == 1 { gsub( / /, "_" ) ; print ; }' )"
		madeNo=$(( madeNo + 1 ))
	done
}

rigReset
{ cat "$rigTmp/agent.env.base" ; printf 'SPAWN_TIER_NORMAL=rig-cli\n' ; } > "$rigTmp/ws/.local/.agents/magic-team.agent.env" ; printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigTmp/ws/.local/.agents/preset-rig-cli.agent.env"
rigSpawn rig-cli ; rigOpRc=$?
rigAssert "the spawn ran and launched"                    "$rigOpRc:$( LC_ALL=C grep -c '^LAUNCHED=true$' "$rigTmp/op.out" )" 0:1
rigAssert "one start post, the first post, a root, with the CLI resolved before it: no placeholder" \
	"$( rigPostsMade | LC_ALL=C awk '$3 == "🚀_session_start" { print $1 ":" $2 ; }' ):$( LC_ALL=C grep -l -F '🤖 configured' "$rigTmp/scenario"/post.[0-9]* 2> /dev/null | LC_ALL=C awk 'END { print NR ; }' )" "1:root:0"
rigAssert "the root opens with the session's box, its title the session and its subtitle one date, then the starter's own run box, and nothing outside the boxes" \
	"$( rigBoxes "$rigTmp/scenario/post.1" | LC_ALL=C grep '^BOX ' | rigMask | LC_ALL=C sed -E 's/`[0-9a-f]{8}`/`<id>`/' | LC_ALL=C tr '\n' '|' ):$( rigShape "$rigTmp/scenario/post.1" )" 'BOX [thread] session `<id>` | <date {ago}>|BOX [bust_in_silhouette] magic-tester (run `<id>`) | <date {date_short_pretty} at {time}>|:0:0:0:0:0'
rigAssert "the session's box says who started it, and names no session thread, since a session that starts alone has none: a tracking thread is never one; the run's box the resolved CLI, how it runs, and everything else settled before it" \
	"$( LC_ALL=C rigYes grep -q -F '"text":"🚀 session start — by *magic-tester*"' "$rigTmp/scenario/post.1" ):$( LC_ALL=C grep -c -F 'session thread' "$rigTmp/scenario/post.1" ):$( LC_ALL=C rigYes grep -q -F '"text":"▶️ run start\n🤖 rig-cli · runs: native · wait: true · dispatch: `none`"' "$rigTmp/scenario/post.1" )" yes:0:yes
rigAssert "and leaves out what is not known, with no placeholder" "$( LC_ALL=C grep -c -e 'tier: -' -e 'routine: -' -e ': - ' "$rigTmp/scenario/post.1" )" 0
rigAssert "a compact root: each id its first 8 characters, in its box's title, the starter's run id the session's own; no parent when there is none, no tracking name that is the session's own, no output, receipt or context" \
	"$( rigBoxes "$rigTmp/scenario/post.1" | LC_ALL=C grep '^BOX ' | LC_ALL=C grep -o -E '`[0-9a-f]{8}`' | LC_ALL=C sort -u | LC_ALL=C awk 'END { print NR ; }' ):$( LC_ALL=C grep -c -e 'parent: ' -e 'tracking: ' -e 'output: ' -e 'receipt: ' -e 'context: ' -e 'spawn: ' -e 'joined `' "$rigTmp/scenario/post.1" )" 1:0
rigAssert "when it started is a date token, sent as one: unescaped, in its context" \
	"$( rigBoxes "$rigTmp/scenario/post.1" | LC_ALL=C grep -c -E '^~ .* · started: <!date\^[0-9]+\^\{date_num\} \{time\}\|[0-9: -]+ UTC>$' ):$( LC_ALL=C grep -c -e '&lt;!date' "$rigTmp/scenario/post.1" )" 1:0
rigAssert "no chat.update call is ever made"              "$( rigCalls chat.update )" 0
rigAssert "the launch agreed with it, so the only reply is the end post, in its thread" \
	"$( rigPostsMade | LC_ALL=C awk 'NR > 1 { printf "%s %s ", $2, $3 ; }' )" "1700000001.000101 🏁_run_end "

rigReset
{ cat "$rigTmp/agent.env.base" ; printf 'SPAWN_TIER_NORMAL=scaleway\nSPAWN_HARNESS_TIER=light\n' ; } > "$rigTmp/ws/.local/.agents/magic-team.agent.env" ; printf 'PRESET_CLI_SERVICE=scaleway\n' > "$rigTmp/ws/.local/.agents/preset-scaleway.agent.env"
rigSpawn rig-other ; rigOpRc=$?
rigAssert "a harness leg: the start post says so, with its tier" \
	"$rigOpRc:$( LC_ALL=C rigYes grep -q -F '\n🤖 scaleway · runs: harness · tier: light · wait: true · dispatch: `none`' "$rigTmp/scenario/post.1" )" 0:yes
rigAssert "a fact learned after the start (another CLI launched) is a reply in its thread, never an edit" \
	"$( rigCalls chat.update ):$( rigPostsMade | LC_ALL=C awk '$3 == "⚠️_notice" { print $2 ; }' ):$( LC_ALL=C rigYes grep -q -F '⚠️ notice: launched on rig-other, not on scaleway as resolved for the start post' "$rigTmp/scenario/post.2" )" \
	"0:1700000001.000101:yes"
rigAssert "the root post comes before any reply: the start, then the launch fact, then the end, each later one in the root's thread" \
	"$( rigPostsMade | LC_ALL=C awk '{ printf "%s %s %s; ", $1, $2, $3 ; }' )" \
	"1 root 🚀_session_start; 2 1700000001.000101 ⚠️_notice; 3 1700000001.000101 🏁_run_end; "

echo "-- a joining spawn's start entry names the session it joined, and the parent only where it differs from the session --"
rigJoinSession="154edb9e-3291-4654-a4bf-c15968a2c588"
## The thread records the spawns above left, each a session of its own: none is this session's.
rigThreadsBefore="$( find "$rigTmp/ws/.local/agents/sessions" -name event-track.thread 2> /dev/null | LC_ALL=C awk 'END { print NR ; }' )"
rigReset
{ cat "$rigTmp/agent.env.base" ; printf 'SPAWN_TIER_NORMAL=rig-cli\n' ; } > "$rigTmp/ws/.local/.agents/magic-team.agent.env" ; printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigTmp/ws/.local/.agents/preset-rig-cli.agent.env"
rigSpawn rig-cli "$rigJoinSession" "$rigJoinSession" ; rigOpRc=$?
rigAssert "spawned from the session's own spawn: the session it joined, short, no parent or tracking that only repeat it, and nothing of the session's own: no session box, no session thread" \
	"$rigOpRc:$( LC_ALL=C rigYes grep -q -F '"text":"▶️ run start · joined `154edb9e`\n🤖 rig-cli' "$rigTmp/scenario/post.1" ):$( LC_ALL=C grep -c -e 'parent: ' -e 'tracking: ' -e 'session start' -e '🧵' -e '"name":"thread"' "$rigTmp/scenario/post.1" )" 0:yes:0
rigAssert "its session had no thread, so its start entry opened one, recorded as the session's and under no id of its own" \
	"$( LC_ALL=C rigYes grep -q -F 'thread_ts' "$rigTmp/scenario/post.1" ):$(< "$rigTmp/ws/.local/agents/sessions/$rigJoinSession/event-track.thread" ):$( find "$rigTmp/ws/.local/agents/sessions" -name event-track.thread 2> /dev/null | LC_ALL=C grep -c -v "/$rigJoinSession/" )" "no:CRIGTRACK:1700000001.000101:$rigThreadsBefore"
rigReset
rigSpawn rig-cli "3f2488f9-2c54-4b8c-9f92-f1e330e00d14" "$rigJoinSession" ; rigOpRc=$?
rigAssert "spawned from another spawn in it: that parent is kept, short, and its start entry is a reply in the session's thread" \
	"$rigOpRc:$( LC_ALL=C rigYes grep -q -F '"text":"parent: `3f2488f9`' "$rigTmp/scenario/post.1" ):$( LC_ALL=C rigYes grep -q -F '"thread_ts":"1700000001.000101"' "$rigTmp/scenario/post.1" )" 0:yes:yes
cp "$rigTmp/agent.env.base" "$rigTmp/ws/.local/.agents/magic-team.agent.env"

echo "-- one event-track thread per coworking session: every participant posts into it, each one's run its own --"

## magic-coordinator starts a session native, magic-tester joins on a harness tier; then a third alone.
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigTmp/skills/magic-coordinator/magic-coordinator.basic.md"
rigReset
{ cat "$rigTmp/agent.env.base" ; printf 'SPAWN_TIER_NORMAL=rig-cli\n' ; } > "$rigTmp/ws/.local/.agents/magic-team.agent.env" ; printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigTmp/ws/.local/.agents/preset-rig-cli.agent.env"
rigSpawnMember=magic-coordinator rigSpawn rig-cli
rigCow="$( LC_ALL=C sed -n '/^SESSION_ID=/ { s///p ; q ; }' "$rigTmp/op.out" )"
[ -n "$rigCow" ] && [ -f "$rigTmp/ws/.local/agents/spawned/$rigCow/$rigCow.spawn.md" ] || rigRefuse "the rig did not start a coworking session: $( LC_ALL=C grep -m1 ERROR "$rigTmp/op.err" )"
{ cat "$rigTmp/agent.env.base" ; printf 'SPAWN_TIER_NORMAL=scaleway\nSPAWN_HARNESS_TIER=light\n' ; } > "$rigTmp/ws/.local/.agents/magic-team.agent.env" ; printf 'PRESET_CLI_SERVICE=scaleway\n' > "$rigTmp/ws/.local/.agents/preset-scaleway.agent.env"
rigSpawnMember=magic-tester rigSpawn rig-other "$rigCow" "$rigCow"
rigJoiner="$( find "$rigTmp/ws/.local/agents/spawned/$rigCow" -maxdepth 1 -name '*.spawn.md' 2> /dev/null | LC_ALL=C awk -v cowId="$rigCow" '{ sub( /.*\//, "" ) ; sub( /\.spawn\.md$/, "" ) ; } $0 != cowId && ! joinerFound { print ; joinerFound = 1 ; }' )"
[ -n "$rigJoiner" ] || rigRefuse "the rig's second spawn did not join the session's sandbox: $( LC_ALL=C grep -m1 ERROR "$rigTmp/op.err" )"
rigCowThread="1700000001.000101"
rigAssert "two spawns in one session share one thread: the starter's start is its first post, and everything after is a reply in it, the joiner's start too" \
	"$( rigPostsMade | LC_ALL=C awk '{ printf "%s %s %s; ", $1, $2, $3 ; }' )" \
	"1 root 🚀_session_start; 2 $rigCowThread 🏁_run_end; 3 $rigCowThread ▶️_run_start; 4 $rigCowThread ⚠️_notice; 5 $rigCowThread 🏁_run_end; "
rigAssert "the thread has one record, keyed by the session's id: the joiner has none of its own, and the shared sandbox holds no pointer to it" \
	"$(< "$rigTmp/ws/.local/agents/sessions/$rigCow/event-track.thread" ):$( [ -e "$rigTmp/ws/.local/agents/sessions/$rigJoiner/event-track.thread" ] && printf own || printf none ):$( [ -e "$rigTmp/ws/.local/agents/spawned/$rigCow/event-track.thread" ] && printf pointer || printf none )" \
	"CRIGTRACK:$rigCowThread:none:none"
rigAssert "both spawn records name that one thread" \
	"$( LC_ALL=C grep -h '^agent-log-thread: ' "$rigTmp/ws/.local/agents/spawned/$rigCow/$rigCow.spawn.md" "$rigTmp/ws/.local/agents/spawned/$rigCow/$rigJoiner.spawn.md" | LC_ALL=C sort -u )" "agent-log-thread: CRIGTRACK:$rigCowThread"
rigAssert "the first post: the session's box holds its id and who started it, and nothing of a run -- no CLI, tier or host is the session's" \
	"$( rigBoxes "$rigTmp/scenario/post.1" | LC_ALL=C awk 'NR > 1 && /^BOX / { pastFirst = 1 ; } ! pastFirst { print ; }' | rigMask | LC_ALL=C tr '\n' '|' )" \
	"BOX [thread] session \`${rigCow:0:8}\` | <date {ago}>|🚀 session start — by *magic-coordinator*|"
rigAssert "the starter's own start entry is the second box of that post: its member, its run, its CLI and how it runs" \
	"$( rigBoxes "$rigTmp/scenario/post.1" | LC_ALL=C awk '/^BOX / { boxNo++ ; } boxNo == 2 && ! /^~ / { print ; }' | rigMask | LC_ALL=C tr '\n' '|' )" \
	"BOX [bust_in_silhouette] magic-coordinator (run \`${rigCow:0:8}\`) | <date {date_short_pretty} at {time}>|▶️ run start|🤖 rig-cli · runs: native · wait: true · dispatch: \`none\`|"
rigAssert "the joiner's start entry, a reply: its own member, run, CLI and tier, the session it joined, and no session box" \
	"$( rigBoxes "$rigTmp/scenario/post.3" | LC_ALL=C grep -v '^~ ' | rigMask | LC_ALL=C tr '\n' '|' )" \
	"BOX [bust_in_silhouette] magic-tester (run \`${rigJoiner:0:8}\`) | <date {date_short_pretty} at {time}>|▶️ run start · joined \`${rigCow:0:8}\`|🤖 scaleway · runs: harness · tier: light · wait: true · dispatch: \`none\`|"
rigAssert "the first post still reads right after the join: the starter's CLI is in the starter's box alone, the joiner's nowhere in it" \
	"$( LC_ALL=C grep -c -F '🤖 rig-cli' "$rigTmp/scenario/post.1" ):$( LC_ALL=C grep -c -e scaleway -e rig-other -e 'tier: light' "$rigTmp/scenario/post.1" )" "1:0"
rigAssert "each end post is that participant's: its own box, its own CLI, outcome and exit" \
	"$( rigBoxes "$rigTmp/scenario/post.2" | LC_ALL=C grep -e '^BOX ' -e '^🏁' -e '^🤖 ' | rigMask | LC_ALL=C tr '\n' '|' ):$( rigBoxes "$rigTmp/scenario/post.5" | LC_ALL=C grep -e '^BOX ' -e '^🏁' -e '^🤖 ' | rigMask | LC_ALL=C tr '\n' '|' )" \
	"BOX [bust_in_silhouette] magic-coordinator (run \`${rigCow:0:8}\`) | <date {date_short_pretty} at {time}>|🏁 run end · succeeded · exit 0 · launched: true|🤖 rig-cli · armed: unknown|:BOX [bust_in_silhouette] magic-tester (run \`${rigJoiner:0:8}\`) | <date {date_short_pretty} at {time}>|🏁 run end · succeeded · exit 0 · launched: true|🤖 rig-other · armed: unknown|"
rigAssert "and the launch fact is the joiner's" \
	"$( rigBoxes "$rigTmp/scenario/post.4" | LC_ALL=C grep -e '^BOX ' -e '^⚠️' | rigMask | LC_ALL=C tr '\n' '|' )" \
	"BOX [bust_in_silhouette] magic-tester (run \`${rigJoiner:0:8}\`) | <date {date_short_pretty} at {time}>|⚠️ notice: launched on rig-other, not on scaleway as resolved for the start post|"
rigAssert "no post but the first carries a session box" "$( LC_ALL=C grep -l -F '"name":"thread"' "$rigTmp/scenario"/post.[0-9]* | LC_ALL=C sed 's:.*/post\.::' | LC_ALL=C tr '\n' ' ' )" "1 "
cp "$rigTmp/agent.env.base" "$rigTmp/ws/.local/.agents/magic-team.agent.env"

echo "   the feed: one poster per participant, both into the session's thread"
rigFeedBefore="$( rigPostNo )"
env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
	MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
	MDAT_SKILLSET_ROOT="$rigTmp/skills" RIG_SCENARIO="$rigTmp/scenario" RIG_TMP="$rigTmp" RIG_STARTER="$rigCow" RIG_JOINER="$rigJoiner" RIG_THREAD="CRIGTRACK:$rigCowThread" MDAT_SPAWN_PROXY_OWN_FEED=yes \
	bash -c '
		case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
		case "$( command -v curl )" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: curl is not the rig fake" >&2 ; exit 99 ;; esac
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || { echo "RIG-GUARD: the process helper of the rig is missing from the package" >&2 ; exit 99 ; }
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackFeed.include || { echo "RIG-GUARD: the feed library does not load" >&2 ; exit 99 ; }
		AgentsEventTrackFeedOpen "$RIG_STARTER" "$RIG_THREAD" ; AgentsEventTrackFeedOpen "$RIG_JOINER" "$RIG_THREAD"
		AgentsEventTrackFeedRun "$RIG_STARTER" magic-coordinator "$RIG_THREAD" & feedStarter=$!
		AgentsEventTrackFeedRun "$RIG_JOINER" magic-tester "$RIG_THREAD" & feedJoiner=$!
		rigProcNote "$feedStarter" "$feedJoiner"
		for lineNo in 1 2 3 4 ; do
			printf "2030-01-01T00:20:0%sZ TOOL Read path=/a/starter-%s.md -> ok 10B/1L 1ms\n" "$lineNo" "$lineNo" | AgentsEventTrackFeedAppend "$RIG_STARTER"
			printf "2030-01-01T00:20:0%sZ TOOL Read path=/b/joiner-%s.md -> ok 10B/1L 1ms\n" "$lineNo" "$lineNo" | AgentsEventTrackFeedAppend "$RIG_JOINER"
			sleep 1
		done
		printf "2030-01-01T00:20:05Z MODEL model=rig-model-b service=scaleway host=api.rig.example\n" | AgentsEventTrackFeedAppend "$RIG_JOINER"
		sleep 5
		printf "2030-01-01T00:20:06Z RESTART n=1 summary=10B\n" | AgentsEventTrackFeedAppend "$RIG_JOINER"
		printf "2030-01-01T00:20:07Z TOOL Read path=/a/starter-5.md -> ok 10B/1L 1ms\n" | AgentsEventTrackFeedAppend "$RIG_STARTER"
		printf "2030-01-01T00:20:07Z TOOL Read path=/b/joiner-5.md -> ok 10B/1L 1ms\n" | AgentsEventTrackFeedAppend "$RIG_JOINER"
		sleep 12
		rigProcSignal TERM "$feedStarter" "$feedJoiner" || : ; wait "$feedStarter" "$feedJoiner" 2> /dev/null || :
	' > "$rigTmp/feed.out" 2> "$rigTmp/feed.err"
rigPush
rigFeedPosts(){ ## -> the numbers of the posts the feed made
	local feedNo feedTotal
	feedTotal="$( rigPostNo )"
	feedNo=$(( rigFeedBefore + 1 ))
	while [ "$feedNo" -le "$feedTotal" ] ; do printf '%s\n' "$feedNo" ; feedNo=$(( feedNo + 1 )) ; done
}
rigFeedOrder(){ ## file name stem -> the numbers of its lines over the feed's posts, in the order posted
	local orderNo
	for orderNo in $( rigFeedPosts ) ; do
		LC_ALL=C grep -o -E "$1-[0-9]+\\.md" "$rigTmp/scenario/post.$orderNo" | LC_ALL=C awk -v nameStem="$1-" '{ $0 = substr( $0, length( nameStem ) + 1 ) ; sub( /\.md$/, "" ) ; } ! markerSeen[$0]++'
	done | LC_ALL=C tr '\n' ' '
}
rigAssert "the feed made posts, every one a reply in the session's thread" \
	"$( [ "$( rigFeedPosts | LC_ALL=C grep -c . )" -ge 2 ] && printf several || printf few ):$( for rigFeedNo in $( rigFeedPosts ) ; do LC_ALL=C grep -q -F "\"thread_ts\":\"$rigCowThread\"" "$rigTmp/scenario/post.$rigFeedNo" || printf 'not-in-thread:%s ' "$rigFeedNo" ; done )" "several:"
rigAssert "each participant's own lines are all there, once, in its own order" "$( rigFeedOrder starter ):$( rigFeedOrder joiner )" "1 2 3 4 5 :1 2 3 4 5 "
rigAssert "two participants' lines never share a post, so never a box" \
	"$( for rigFeedNo in $( rigFeedPosts ) ; do LC_ALL=C grep -q -F 'starter-' "$rigTmp/scenario/post.$rigFeedNo" || continue ; LC_ALL=C grep -q -F 'joiner-' "$rigTmp/scenario/post.$rigFeedNo" || continue ; printf 'mixed:%s ' "$rigFeedNo" ; done )" ""
rigAssert "each one's lines are in its own member's box" \
	"$( for rigFeedNo in $( rigFeedPosts ) ; do rigBoxes "$rigTmp/scenario/post.$rigFeedNo" | LC_ALL=C awk '/^BOX / { boxName = $3 ; next ; } /starter-/ { print "starter:" boxName ; } /joiner-/ { print "joiner:" boxName ; }' ; done | LC_ALL=C sort -u | LC_ALL=C tr '\n' ' ' )" \
	"joiner:magic-tester starter:magic-coordinator "
rigAssert "the joiner's model line and its restart are shown as the joiner's run: a box naming its member and its own id" \
	"$( for rigFeedNo in $( rigFeedPosts ) ; do rigBoxes "$rigTmp/scenario/post.$rigFeedNo" | rigMask | LC_ALL=C awk '/^BOX / { boxLine = $0 ; next ; } /^🤖 model/ || /^♻️ restart/ { print boxLine "|" $0 ; }' ; done | LC_ALL=C tr '\n' ';' )" \
	"BOX [bust_in_silhouette] magic-tester (run \`${rigJoiner:0:8}\`) | <date {date_short_pretty} at {time}>|🤖 model \`rig-model-b\` · scaleway on api.rig.example;BOX [bust_in_silhouette] magic-tester (run \`${rigJoiner:0:8}\`) | <date {date_short_pretty} at {time}>|♻️ restart 1 · summary 10 B;"
rigAssert "neither buffer keeps a line once its poster stopped" \
	"$( cat "$rigTmp/ws/.local/agents/sessions/$rigCow/feed" "$rigTmp/ws/.local/agents/sessions/$rigCow/feed.posting" "$rigTmp/ws/.local/agents/sessions/$rigJoiner/feed" "$rigTmp/ws/.local/agents/sessions/$rigJoiner/feed.posting" 2> /dev/null | LC_ALL=C grep -c . ):$( [ -d "$rigTmp/ws/.local/agents/sessions/$rigCow" ] && [ -d "$rigTmp/ws/.local/agents/sessions/$rigJoiner" ] && printf present || printf absent )" 0:present

echo "   the second participant's refusal, grant and housekeeping, and a session on a per-spawn record"
rigPostThread(){ ## post number -> its thread, or root
	local threadOf
	threadOf="$( LC_ALL=C sed -n '/.*"thread_ts":"\([0-9.]*\)".*/ { s//\1/p ; q ; }' "$rigTmp/scenario/post.$1" 2> /dev/null )"
	printf '%s' "${threadOf:-root}"
}
rigOp /dev/null --intern-op-permission-refusal-log magic-tester --session-id "$rigJoiner" --tool Write --target /x/rig-cow.txt --reason rig
rigCowRefusal="$( LC_ALL=C sed -n '/^\(refusal-[0-9a-f-]*\)$/ { p ; q ; }' "$rigTmp/op.out" )"
[ -n "$rigCowRefusal" ] || rigRefuse "the rig logged no refusal for the joiner: $( LC_ALL=C grep -m1 ERROR "$rigTmp/op.err" )"
rigAssert "the joiner's refusal is a reply in the session's thread, naming its member and its run" \
	"$( rigPostThread "$( rigPostNo )" ):$( rigBoxes "$rigTmp/scenario/post.$( rigPostNo )" | LC_ALL=C grep -e '^BOX ' -e '^🚫' -e '^member: ' | rigMask | LC_ALL=C tr '\n' '|' )" \
	"$rigCowThread:BOX [gear] system | run \`${rigJoiner:0:8}\` · <date {date_short_pretty} at {time}>|🚫 refusal: Permission refused · \`Write\` → \`/x/rig-cow.txt\` · 👤 magic-tester|"
rigOp /dev/null --intern-op-permission-grant-open human-owner --session-id "$rigJoiner" --refusal-id "$rigCowRefusal" --kind once
rigAssert "its grant too, where the refusal is" \
	"$( LC_ALL=C grep -c '^GRANT: once ' "$rigTmp/op.out" ):$( rigPostThread "$( rigPostNo )" ):$( rigBoxes "$rigTmp/scenario/post.$( rigPostNo )" | LC_ALL=C grep -c -F '✅ permission granted' )" "1:$rigCowThread:1"
type AgentsToolsEventTrackThreadWrite > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.EventTrackThread.include
AgentsToolsEventTrackThreadWrite "$rigTmp/ws/.local/agents/spawned/$rigCow" CRIGTRACK:1700000001.000999 || rigRefuse "the rig's stray thread record was not written"
printf '%s\n' "export MDAT_SPAWN_SESSION_ID='$rigJoiner' MDAT_SPAWN_SANDBOX_ROOT='$rigTmp/ws/.local/agents/spawned/$rigCow'" \
	'. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.SpawnSandbox.include' \
	"AgentsToolsHousekeepingReport magic-tester 'housekeeping: rig-cow closed one record'" > "$rigTmp/housekeeping.script"
rigOp "$rigTmp/housekeeping.script" --intern-mcp-execute ; rigOpRc=$?
rigAssert "the joiner's housekeeping report lands in the session's thread, found by its own id, never where a file of the shared sandbox points" \
	"$rigOpRc:$( rigPostThread "$( rigPostNo )" ):$( rigBoxes "$rigTmp/scenario/post.$( rigPostNo )" | LC_ALL=C grep -c -F 'housekeeping: rig-cow closed one record' ):$( LC_ALL=C grep -l -F '1700000001.000999' "$rigTmp/scenario"/post.[0-9]* 2> /dev/null | LC_ALL=C awk 'END { print NR ; }' )" "0:$rigCowThread:1:0"
rm -f "$rigTmp/ws/.local/agents/spawned/$rigCow/event-track.thread"
rigAssert "the session still has its one thread, and no participant a record of its own" \
	"$(< "$rigTmp/ws/.local/agents/sessions/$rigCow/event-track.thread" ):$( [ -e "$rigTmp/ws/.local/agents/sessions/$rigJoiner/event-track.thread" ] && printf own || printf none )" "CRIGTRACK:$rigCowThread:none"
rigOld="0000aaaa-1111-4222-8333-444455556666"
printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: magic-tester\nstatus: spawn-started\nagent-log-thread: CRIGTRACK:1700000001.000900\n---\n\n# Spawn session: %s\n' "$rigCow" "$rigOld" "$rigOld" | ( rigOwnerWs="$rigTmp/ws" rigOwnerStore AgentsSpawnRecordWrite "$rigOld" "$rigCow" ) || rigRefuse "the rig's per-spawn record was not written"
( AgentsToolsEventTrackSessionFolderInto rigOldFolder "$rigOld" "$rigTmp/ws" && AgentsToolsEventTrackThreadWrite "$rigOldFolder" CRIGTRACK:1700000001.000900 ) || rigRefuse "the rig's per-spawn thread record was not written"
rigOp /dev/null --intern-op-permission-refusal-log magic-tester --session-id "$rigOld" --tool Write --target /x/rig-old.txt --reason rig
rigAssert "a spawn still running on its own per-spawn record keeps posting to its own thread, and its record is left as stored" \
	"$( rigPostThread "$( rigPostNo )" ):$(< "$rigTmp/ws/.local/agents/sessions/$rigOld/event-track.thread" ):$(< "$rigTmp/ws/.local/agents/sessions/$rigCow/event-track.thread" )" \
	"1700000001.000900:CRIGTRACK:1700000001.000900:CRIGTRACK:$rigCowThread"
rigOwnBefore="$( rigPostNo )"
{ cat "$rigTmp/agent.env.base" ; printf 'SPAWN_TIER_NORMAL=rig-cli\n' ; } > "$rigTmp/ws/.local/.agents/magic-team.agent.env" ; printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigTmp/ws/.local/.agents/preset-rig-cli.agent.env"
rigSpawn rig-cli
cp "$rigTmp/agent.env.base" "$rigTmp/ws/.local/.agents/magic-team.agent.env"
rigOwn="$( LC_ALL=C sed -n '/^SESSION_ID=/ { s///p ; q ; }' "$rigTmp/op.out" )"
rigAssert "a spawn starting its own session opens its own thread: its start post is a first post, with its own session box, recorded under its own id" \
	"$( [ -n "$rigOwn" ] && [ "$rigOwn" != "$rigCow" ] && printf other || printf same ):$( rigPostThread "$(( rigOwnBefore + 1 ))" ):$( LC_ALL=C grep -c -F '"name":"thread"' "$rigTmp/scenario/post.$(( rigOwnBefore + 1 ))" ):$(< "$rigTmp/ws/.local/agents/sessions/$rigOwn/event-track.thread" )" \
	"other:root:1:CRIGTRACK:1700000001.$( printf '%06d' "$(( 100 + rigOwnBefore + 1 ))" )"
rigAssert "and its end is a reply in that thread, not in the other session's" "$( rigPostThread "$( rigPostNo )" )" "1700000001.$( printf '%06d' "$(( 100 + rigOwnBefore + 1 ))" )"

echo "-- a start post says what its run is for: the spawner's own description, and the task as the records say it --"
rigRender start "$rigTmp/k-task" /dev/null what='fix the loader' task-title='Fix the vars loader' task-item=task-rig task-dispatch=dispatch-1-spawn-proxy-1 \
	task-text='The loader drops a variable. It must keep the whole value.' cli=rig-cli
rigAssert "the description on the first line, the task's title with both names, the longer text as a line of the box, then the run's facts" \
	"$( rigMask < "$rigTmp/k-task/000001" | LC_ALL=C tr '\n' '|' )" \
	'BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <date {date_short_pretty} at {time}>|▶️ run start — fix the loader|📋 Fix the vars loader · `task-rig` · `dispatch-1-spawn-proxy-1`|The loader drops a variable. It must keep the whole value.|🤖 rig-cli|'
rigAssert "the same as plain text" "$( LC_ALL=C awk 'NR >= 2 && NR <= 4 { printf "%s|", $0 ; }' "$rigTmp/k-task/000001.plain.001" )" \
	'▶️ run start — fix the loader|📋 Fix the vars loader · `task-rig` · `dispatch-1-spawn-proxy-1`|The loader drops a variable. It must keep the whole value.|'
rigRender start "$rigTmp/k-task-none" /dev/null cli=rig-cli
rigAssert "with no description and no task text there is no such line, and no empty one" \
	"$( rigMask < "$rigTmp/k-task-none/000001" | LC_ALL=C tr '\n' '|' ):$( LC_ALL=C grep -c -e '^$' -e '📋' "$rigTmp/k-task-none/000001.plain.001" )" \
	'BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <date {date_short_pretty} at {time}>|▶️ run start|🤖 rig-cli|:0'
## The one task-in-words reader: the tracked item's title and first paragraph, else the brief.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"/*/AgentsTools.TaskText.include || rigRefuse "the task text library does not load"
rigBoardStates "$rigTmp/data" running backlog
printf -- '---\nstatus: task\nowner: magic-tester\n---\n\n# Fix the vars loader\n\nThe loader drops a variable whose value holds an equals sign. It must keep the whole value! Add a check for it. Then run the suite? A fifth sentence that must not show.\n\n## Notes\n\nnot the first paragraph\n' | rigStoreItem "$rigTmp/data" board backlog task-rig-start.md
printf -- '---\nowner: magic-tester\ntracks: task-rig-start\n---\n\n# Spawn-proxy dispatch: magic-tester\n\n## Brief\n\nbrief text of the dispatch.\n' | rigStoreItem "$rigTmp/data" board running dispatch-rig-tracks.md
printf -- '---\nowner: magic-tester\n---\n\n# Spawn-proxy dispatch: magic-tester\n\n## Brief\n\nSPAWN-PREPARE-BRIEF: magic-tester\ntool-routing: rig\nWhen done, hand back and Wait until dismissed.\n\nPlease fix the loader with the token sk-ant-api03-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA. Keep the tests green.\n\n## Your sandbox\n\nout\n' | rigStoreItem "$rigTmp/data" board running dispatch-rig-own.md
printf -- '---\nowner: magic-tester\n---\n\n# Spawn-proxy dispatch: magic-tester\n\n## Brief\n\n' | rigStoreItem "$rigTmp/data" board running dispatch-rig-empty.md
rigAssert "a dispatch that tracks a task: the task's title, both names, and its first paragraph cut at a sentence end, four sentences at most" \
	"$( AgentsToolsTaskText "$rigTmp/data/board/running/dispatch-rig-tracks.md" | LC_ALL=C tr '\t\n' '=|' )" \
	'title=Fix the vars loader|item=task-rig-start|dispatch=dispatch-rig-tracks|text=The loader drops a variable whose value holds an equals sign. It must keep the whole value! Add a check for it. Then run the suite?|'
rigAssert "a dispatch that tracks none: its own heading, and the first paragraph of its brief after the tooling's block, redacted" \
	"$( AgentsToolsTaskText "$rigTmp/data/board/running/dispatch-rig-own.md" | LC_ALL=C tr '\t\n' '=|' )" \
	'title=Spawn-proxy dispatch: magic-tester|dispatch=dispatch-rig-own|text=Please fix the loader with the token [redacted]. Keep the tests green.|'
rigAssert "no task text: no text line, and no name with nothing beside it" \
	"$( AgentsToolsTaskText "$rigTmp/data/board/running/dispatch-rig-empty.md" | LC_ALL=C tr '\t\n' '=|' )" 'title=Spawn-proxy dispatch: magic-tester|dispatch=dispatch-rig-empty|'
rigAssert "a first sentence longer than the limit is cut at 480 bytes, with an ellipsis" \
	"$( printf -- '---\n---\n\n# T\n\n%0600d no sentence end\n' 0 | rigStoreItem "$rigTmp/data" board backlog task-rig-long.md ; AgentsToolsTaskText "$rigTmp/data/board/backlog/task-rig-long.md" | LC_ALL=C awk 'sub( /^text\t/, "" ) { print length( $0 ) ":" ( substr( $0, length( $0 ) - 2 ) == "\342\200\246" ? "ellipsis" : "none" ) ; }' )" "483:ellipsis"
rigAssert "a description somebody gave is one line, redacted, cut as a message is" \
	"$( AgentsToolsTaskTextLine "$( printf 'first line\nsecond line %0130d' 0 )" | LC_ALL=C awk '{ print substr( $0, 1, 22 ) ":" length( $0 ) ; }' )" "first line second line:123"
rigReset
{ cat "$rigTmp/agent.env.base" ; printf 'SPAWN_TIER_NORMAL=rig-cli\n' ; } > "$rigTmp/ws/.local/.agents/magic-team.agent.env" ; printf 'PRESET_CLI_SERVICE=rig-cli\n' > "$rigTmp/ws/.local/.agents/preset-rig-cli.agent.env"
rigSpawnArgs=( --from-board task-rig-start.md --dispatch-doc:create --description 'fix the loader for the vars file' )
rigSpawn rig-cli
rigTaskDispatch="$( LC_ALL=C sed -n '/^DISPATCH_ITEM=/ { s///p ; q ; }' "$rigTmp/op.out" )"
rigTaskSession="$( LC_ALL=C sed -n '/^SESSION_ID=/ { s///p ; q ; }' "$rigTmp/op.out" )"
[ -n "$rigTaskDispatch" ] || rigRefuse "the rig's spawn made no dispatch item: $( LC_ALL=C grep -m1 ERROR "$rigTmp/op.err" )"
rigAssert "its start entry: the description on the first line, the task's title with both names, and the task's own text below" \
	"$( rigBoxes "$rigTmp/scenario/post.1" | LC_ALL=C awk '/^BOX / { boxNo++ ; } boxNo == 2 && ++lineNo >= 2 && lineNo <= 4 { printf "%s|", $0 ; }' )" \
	"▶️ run start — fix the loader for the vars file|📋 Fix the vars loader · \`task-rig-start\` · \`${rigTaskDispatch%.md}\`|The loader drops a variable whose value holds an equals sign. It must keep the whole value! Add a check for it. Then run the suite?|"
rigAssert "the description is kept on the dispatch record and on the spawn's record, and the session is titled by the document it was given" \
	"$( cat "$rigTmp/data/board"/*/"$rigTaskDispatch" 2> /dev/null | LC_ALL=C grep -c -x -F 'description: fix the loader for the vars file' ):$( LC_ALL=C grep -c -x -F 'description: fix the loader for the vars file' "$rigTmp/ws/.local/agents/spawned/$rigTaskSession/$rigTaskSession.spawn.md" ):$( LC_ALL=C grep -c -x -F "session-comment: Fix the vars loader (${rigTaskSession:0:8})" "$rigTmp/ws/.local/agents/spawned/$rigTaskSession/$rigTaskSession.spawn.md" )" "1:1:1"
printf 'Check the loader against the three sample files. Report what differs.\n' > "$rigTmp/spawn.brief"
rigSpawnArgs=( --from-stdin --dispatch-doc:create )
rigSpawnMember=magic-coordinator rigSpawn rig-cli "$rigTaskSession" "$rigTaskSession"
rigJoinDispatch="$( LC_ALL=C sed -n '/^DISPATCH_ITEM=/ { s///p ; q ; }' "$rigTmp/op.out" )"
rigAssert "a joiner's start entry shows its own: no description on its first line, its own dispatch and its own brief's text" \
	"$( rigBoxes "$( { LC_ALL=C grep -l -F 'joined `' "$rigTmp/scenario"/post.[0-9]* 2> /dev/null ; echo /dev/null ; } | LC_ALL=C sed -n 1p )" | LC_ALL=C awk 'NR >= 2 && NR <= 4 { printf "%s|", $0 ; }' )" \
	"▶️ run start · joined \`${rigTaskSession:0:8}\`|📋 Spawn-proxy dispatch: magic-coordinator · \`${rigJoinDispatch%.md}\`|Check the loader against the three sample files. Report what differs.|"
rigAssert "and no description field is written for it: its dispatch has none, and of the session's two spawn records only the starter's has one" \
	"$( cat "$rigTmp/data/board"/*/"$rigJoinDispatch" 2> /dev/null | LC_ALL=C grep -c '^description: ' ):$( find "$rigTmp/ws/.local/agents/spawned/$rigTaskSession" -maxdepth 1 -name '*.spawn.md' 2> /dev/null | LC_ALL=C awk 'END { print NR ; }' ):$( cat "$rigTmp/ws/.local/agents/spawned/$rigTaskSession"/*.spawn.md 2> /dev/null | LC_ALL=C grep -c '^description: ' )" "0:2:1"
rigSpawnArgs=( --dispatch-doc:none )
printf 'RIG-SPAWN-BRIEF\n' > "$rigTmp/spawn.brief"
cp "$rigTmp/agent.env.base" "$rigTmp/ws/.local/.agents/magic-team.agent.env"

echo "-- no request left for a real host --"
rigAssert "every call was a Slack method the fake answered" "$( LC_ALL=C grep -c -e '^url:' -e '^no-method$' "$rigTmp/scenario/calls" || : )" 0


echo "-- a tracking post names the routine of the run it reports on, beside that run's member and in its metadata --"
MDAT_SKILLSET_ROOT="$rigTmp/skills" rigRender feed "$rigTmp/k-origin" "$rigTmp/lines.blocks" origin=work-duty
rigAssert "the member's own boxes carry its run's routine, another member's and the system's do not" \
	"$( LC_ALL=C awk '/^BOX / { sub( / \| <!date.*/, "" ) ; printf "%s|", $0 ; }' "$rigTmp/k-origin/000001" )" \
	'BOX [bust_in_silhouette] magic-tester/work-duty|BOX [bust_in_silhouette] magic-coordinator|BOX [bust_in_silhouette] magic-tester/work-duty|BOX [bust_in_silhouette] magic-tester/work-duty (run `abcdef01`)|BOX [bust_in_silhouette] magic-tester/work-duty|BOX [gear] system|BOX [bust_in_silhouette] magic-tester/work-duty|'
rigAssert "and so do the plain-text headers" \
	"$( LC_ALL=C rigYes grep -q '^👤 \*magic-tester\*/work-duty' "$rigTmp/k-origin/000001.plain.001" ):$( LC_ALL=C rigYes grep -q '^👤 \*magic-coordinator\*/' "$rigTmp/k-origin/000001.plain.001" )" "yes:no"
rigOriginSid="abcdef02-2345-4000-8000-000000000002"
printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: magic-tester\nroutine: magic-tester.work-duty.routine.md\n---\n' "$rigOriginSid" "$rigOriginSid" \
	| ( rigOwnerWs="$rigTmp/ws" rigOwnerSpawnPut "$rigOriginSid" ) || rigRefuse "the rig's spawn record was not written"
rigReset
rigOp "$rigTmp/lines" --intern-op-event-track-post magic-tester event-track --kind feed --session-id "$rigOriginSid" --from-stdin ; rigOpRc=$?
rigAssert "a post about a run with a record: its box names the run's routine, and its metadata carries it as the origin" \
	"$rigOpRc:$( rigBoxes "$rigTmp/scenario/post.1" | LC_ALL=C grep -c -F 'BOX [bust_in_silhouette] magic-tester/work-duty' ):$( LC_ALL=C rigYes grep -q -F "\"tracking\":\"feed\",\"session\":\"$rigOriginSid\",\"origin\":\"work-duty\"}}" "$rigTmp/scenario/post.1" )" "0:1:yes"
rigQueueRc=0 ; ( MMDAPP="$rigTmp/ws" AgentsEventTrackPostQueueLines magic-tester "$rigOriginSid" CRIGTRACK 1700000000.000100 "$rigTmp/lines" feed ) > /dev/null 2>&1 || rigQueueRc=$?
rigAssert "a window queued into a thread carries the origin in its metadata too" \
	"$rigQueueRc:$( LC_ALL=C grep -rl -F "\"session\":\"$rigOriginSid\",\"origin\":\"work-duty\"}}" "$rigTmp/ws/.local/cache/comms" 2> /dev/null | LC_ALL=C awk 'END { print NR ; }' )" "0:1"
if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ EVENT TRACK POST CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'EVENT_TRACK_POST: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
