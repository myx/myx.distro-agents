#!/usr/bin/env bash
## Behavioural check on the tooling's own tracking posts (--intern-op-event-track-post,
## AgentsTools.InternOpEventTrackPost.include) and where the event-track feed ends them
## (AgentsTools.EventTrackFeed.include): a post is blocks, each a subject (member, session
## or system) then its lines, and goes to Slack as boxes: one `container` block per block,
## its title a rich_text title that opens with an emoji element, its subtitle one Slack date
## token of the form its subject's template gives, its lines in `section` children and a
## kind's secondary details in a `context` child, with no quote bar, no divider and no empty
## line; every kind renders from the template sh-lib/templates/event-track.post.format.md;
## every operation renders as one line by its own template; no post holds a code block or a
## raw transcript line; values are redacted and escaped; one post holds several subjects'
## boxes, a new one only when the subject changes; a start post names short ids and nothing
## that only repeats another; Slack's limits hold, fixed and counted in characters, not
## bytes (3000 to a section, 10 children to a box, 50 blocks to a post with children counted,
## 150 to a subtitle), with nothing cut inside a line or a date token; every post carries a
## short text beside its boxes; a post whose blocks Slack refuses goes once more as plain
## text, in posts of at most 8192 characters, with a warning; no line ends a post early
## (an error, a refusal or a session event included), the open post goes at its 7 s window or at the size limit,
## every post of a channel waits in that channel's outbox and goes in its turn there, oldest first, never two
## messages closer than 7 s, the ones that queued meanwhile collected into one post up to Slack's block limit
## and cut in order when longer, the immediate posts (a start, an end, a refusal, a grant, a notice) included
## and never jumping the queue, with the member and the bot identity unchanged,
## the feed sends its posts one at a time and in order, and never edits one;
## the op posts through the shared Slack call (a rate limit is waited out), threads the
## later parts of a post under the first, logs each post, and has no edit option; a spawn's
## start post is made once, after its CLI is resolved, and what is learned later is a reply.
## Offline: a Slack-shaped fake curl first on PATH answers every call, and every op runs in a
## clean environment whose workspace and data root sit under this rig's own mktemp tree.
set -u
: "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}"
rigLib="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib"
rigFn="$MDLT_ORIGIN/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh"
rigTemplate="$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/templates/event-track.post.format.md"

rigRefuse(){
	echo "⛔ ERROR: $1 -- refusing to report a result" >&2 ; exit 1
}
[ -x "$rigFn" ] || rigRefuse "dispatcher not found: $rigFn"
[ -f "$rigTemplate" ] || rigRefuse "the template is not in the package: $rigTemplate"
## A spawn of this rig that is not waited for starts the control thread of its session, a detached process that
## outlives this check: the rig ends it, before its tree is removed (the guard is in AgentsSessionControlStartCheck).
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-control-threads.include.sh" || rigRefuse "the rig's fixture that ends control threads is missing from the package: sh-test/check-fixtures/rig-control-threads.include.sh"
. "${MDLT_ORIGIN:-$MMDAPP/.local}/myx/myx.distro-agents/sh-test/check-fixtures/rig-temp.include.sh" || exit 1
rigTmp="$( rigTempDir AgentsEventTrackPostCheck )" || exit 1
rigTmp="$( cd "$rigTmp" && pwd -P )" || exit 1
trap 'rigControlThreadsEnd "$rigTmp" ; rm -rf -- "$rigTmp"' EXIT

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
	LC_ALL=C grep -c -x -F -- "$2" "$1" 2>/dev/null || :
}
## What was made to send is read back as JSON, by the package's own reader, into lines to
## assert on. rigFlat: every node as path=value, an array as [count and an object as {count,
## a line break in a value as \n, a bare blocks array under blocks as a payload has it.
## rigBoxes: each `container` block as a line `BOX <title> | <subtitle>` (an emoji element as
## [name], code style in backticks, no subtitle where it has none), then its section lines as
## they are and each context text after `~ `; a section or a context outside a box reads the
## same with no BOX line before it. A text that is not JSON reads NOT-JSON.
cat > "$rigTmp/view.awk" <<'RIG_VIEW_EOF'
BEGIN { jfLibrary = 1 ; }
{ doc = doc ( NR > 1 ? "\n" : "" ) $0 ; }
function head() { if ( inBox && ! headed ) { print "BOX " title ( subtitle != "" ? " | " subtitle : "" ) ; headed = 1 ; } }
END {
	if ( jfWalkText( doc ) != 0 ) { print "NOT-JSON" ; exit 1 ; }
	prefix = ( jfRootChar == "[" ) ? "blocks" : ""
	for ( i = 1 ; i <= jfNodeN ; i++ ) {
		p = prefix jfNodePath[i] ; t = jfNodeType[i] ; v = jfNodeValue[i]
		if ( view == "flat" ) { gsub( /\n/, "\\n", v ) ; print p "=" ( t == "{" || t == "[" ? t : "" ) v ; continue ; }
		if ( p ~ /^blocks\.[0-9]+\.type$/ ) { inBox = ( v == "container" ) ; headed = 0 ; title = "" ; subtitle = "" ; pend = "" ; code = 0 ; }
		else if ( p ~ /^blocks\.[0-9]+\.rich_text_title\.elements\.0\.elements\.[0-9]+\.name$/ ) { title = title "[" v "]" ; }
		else if ( p ~ /^blocks\.[0-9]+\.rich_text_title\.elements\.0\.elements\.[0-9]+\.text$/ ) { pend = v ; }
		else if ( p ~ /^blocks\.[0-9]+\.rich_text_title\.elements\.0\.elements\.[0-9]+\.style\.code$/ ) { code = 1 ; }
		else if ( p ~ /^blocks\.[0-9]+\.rich_text_title\.elements\.0\.elements\.[0-9]+$/ ) { title = title ( code ? "`" pend "`" : pend ) ; pend = "" ; code = 0 ; }
		else if ( p ~ /^blocks\.[0-9]+\.subtitle\.text$/ ) { subtitle = v ; }
		else if ( p ~ /^blocks\.[0-9]+\.child_blocks\.[0-9]+\.text\.text$/ ) { head() ; print v ; }
		else if ( p ~ /^blocks\.[0-9]+\.child_blocks\.[0-9]+\.elements\.[0-9]+\.text$/ ) { head() ; print "~ " v ; }
		else if ( p ~ /^blocks\.[0-9]+\.text\.text$/ ) { print v ; }
		else if ( p ~ /^blocks\.[0-9]+\.elements\.[0-9]+\.text$/ ) { print "~ " v ; }
	}
}
RIG_VIEW_EOF
rigFlat(){ LC_ALL=C awk -v view=flat -f "$rigLib/harness/AgentsHarnessJsonField.awk" -f "$rigTmp/view.awk" < "$1" ; }
rigBoxes(){ LC_ALL=C awk -f "$rigLib/harness/AgentsHarnessJsonField.awk" -f "$rigTmp/view.awk" < "$1" ; }
## A date token as its form alone, <date FORMAT>: the moment of a kind's own line is now.
rigMask(){ LC_ALL=C sed -E 's/<!date\^[0-9]+\^([^|]*)\|[^>]*>/<date \1>/g' ; }
## What the box replaces, counted over the blocks made: a block that is no box, a child that
## is neither a section nor a context, a divider, a line under a quote bar, an empty line.
rigShape(){
	rigFlat "$1" | LC_ALL=C awk '
		/^blocks\.[0-9]+\.type=/ && $0 !~ /=container$/ { loose++ ; }
		/^blocks\.[0-9]+\.child_blocks\.[0-9]+\.type=/ && $0 !~ /=(section|context)$/ { odd++ ; }
		/\.type=divider$/ { divider++ ; }
		/\.text=/ {
			text = substr( $0, index( $0, "=" ) + 1 )
			if ( text ~ /^(>|&gt;)/ || text ~ /\\n(>|&gt;)/ ) quote++
			if ( text == "" || text ~ /^\\n/ || text ~ /\\n\\n/ || text ~ /\\n$/ ) spacer++
		}
		END { print loose + 0 ":" odd + 0 ":" divider + 0 ":" quote + 0 ":" spacer + 0 ; }'
}
## The longest text of one kind among the blocks made, in characters as Slack counts them
## (UTF-16): section, a section's text; context, a context's; subtitle, a box's subtitle.
rigTextMax(){ ## blocks or payload file, section|context|subtitle
	rigFlat "$1" | LC_ALL=C awk -v want="$2" '
		( want == "section" && /^blocks\.[0-9]+\.(child_blocks\.[0-9]+\.)?text\.text=/ ) || ( want == "context" && /^blocks\.[0-9]+\.(child_blocks\.[0-9]+\.)?elements\.[0-9]+\.text=/ ) || ( want == "subtitle" && /^blocks\.[0-9]+\.subtitle\.text=/ ) {
			text = substr( $0, index( $0, "=" ) + 1 )
			gsub( /\\n/, "\n", text ) ; gsub( /[\200-\277]/, "", text ) ; astral = gsub( /[\360-\367]/, "", text )
			if ( length( text ) + 2 * astral > most ) most = length( text ) + 2 * astral
		}
		END { print most + 0 ; }'
}
## How many posts were rendered, and how many blocks one holds, every box's children counted too.
rigPostCount(){ ls "$1" | LC_ALL=C grep -c '\.blocks$' || : ; }
rigBlockCount(){ rigFlat "$1" | LC_ALL=C grep -c -E '^blocks\.[0-9]+(\.child_blocks\.[0-9]+)?\.type=' || : ; }
## The boxes of a post as rigBoxes reads it, one title line each; and the block headers of a
## post's plain-text rendering.
rigHeaders(){ LC_ALL=C grep -e '^BOX ' "$@" ; }
rigPlainHeaders(){ LC_ALL=C grep -e '^👤 ' -e '^🧵 session ' -e '^⚙️ system' "$@" ; }

## The team's members, for a line's by=: two of them.
mkdir -p "$rigTmp/skills/magic-tester" "$rigTmp/skills/magic-coordinator"
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigTmp/skills/magic-tester/magic-tester.basic.md"

## ---------------------------------------------------------------------------
echo "-- every kind renders from the template, as a block of its subject --"
## ---------------------------------------------------------------------------
set -- --rig-none
MDSC_CMD=rig
unset MDAT_SKILLSET_ROOT
. "$rigLib/event-track/AgentsTools.InternOpEventTrackPost.include"
## The render's own workspace, in the rig tree: a Slack account cache of its own, and no
## session directory unless a check below makes one.
rigRenderWs="$rigTmp/render-ws"
rigRenderSid="abcdef01-2345-4000-8000-000000000001"
mkdir -p "$rigRenderWs/.local/.agents"
printf '%s\n' 'rig-generation' 'human-owner=U0RIGOWNER=owner=Owner=Owner=rig' 'magic-devops=-' > "$rigRenderWs/.local/.agents/slack-mention-ids.cache"
rigRender(){ ## kind, out dir, lines file, name=value... -- each post's files, and beside them <n>: its blocks as rigBoxes reads them
	local renderKind="$1" renderDir="$2" renderFrom="$3" renderRc=0 renderPost
	shift 3
	rm -rf "$renderDir" ; mkdir -p "$renderDir"
	MMDAPP="$rigRenderWs" AgentsEventTrackPostRender "$renderKind" magic-tester "$rigRenderSid" "$renderDir" "$renderFrom" "$@" || renderRc=$?
	for renderPost in "$renderDir"/*.blocks ; do
		[ ! -f "$renderPost" ] || rigBoxes "$renderPost" > "${renderPost%.blocks}"
	done
	return "$renderRc"
}
## A box's title elements, each leaf as <n>.<key>=<value>, `|` after each.
rigTitle(){ ## blocks or payload file, box number from 0
	rigFlat "$1" | LC_ALL=C grep -v -E '=[{[][0-9]+$' | LC_ALL=C sed -n "s/^blocks\\.$2\\.rich_text_title\\.elements\\.0\\.elements\\.//p" | LC_ALL=C tr '\n' '|'
}
## A run box: one participant's own run, named by its member and its own id. A system box
## names the run it is about in its subtitle. Neither calls that id the session's.
rigRun='BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <date {date_short_pretty} at {time}>'
rigSystem='BOX [gear] system | run `abcdef01` · <date {date_short_pretty} at {time}>'
rigPlainRun='👤 *magic-tester* (run `abcdef01`)'
rigPlainSystem='⚙️ system · run `abcdef01`'
rigKindsFrom="$( date +%s )"
for rigKindLabel in "start;run;▶️ run start — rig-what" "end;run;🏁 run end · succeeded" "handback;run;📦 handback: none posted" \
	"notice;run;⚠️ notice: rig-what" "refusal;system;🚫 refusal: rig-what" "error;system;⛔ error: rig-what" "activity;system;📋 rig-what" ; do
	rigKind="${rigKindLabel%%;*}" ; rigRest="${rigKindLabel#*;}" ; rigSubject="${rigRest%%;*}" ; rigLabel="${rigRest#*;}"
	rigHeader="$rigRun" ; rigPlainHeader="$rigPlainRun"
	[ "$rigSubject" != "system" ] || { rigHeader="$rigSystem" ; rigPlainHeader="$rigPlainSystem" ; }
	rigRender "$rigKind" "$rigTmp/k-$rigKind" /dev/null what=rig-what cli=rig-cli outcome=succeeded handback='none posted' \
		tokens='in=1100 cache-read=200 cache-write=300 out=1400 (incl. 1 sub-session)'
	rigPost="$rigTmp/k-$rigKind/000001"
	rigAssert "$rigKind: one post, one box of its subject, its subtitle one date of that subject's form, then its own label" \
		"$( rigPostCount "$rigTmp/k-$rigKind" ):$( LC_ALL=C grep -c '^BOX ' "$rigPost" ):$( sed -n 1p "$rigPost" | rigMask ):$( sed -n 2p "$rigPost" )" "1:1:$rigHeader:$rigLabel"
	rigAssert "$rigKind: nothing but the box: no block outside one, no odd child, no divider, no quote bar, no empty line" "$( rigShape "$rigPost.blocks" )" 0:0:0:0:0
	rigAssert "$rigKind: its plain-text rendering keeps its subject's header line, then the label" \
		"$( sed -n 1p "$rigPost.plain.001" ):$( sed -n 2p "$rigPost.plain.001" )" "$rigPlainHeader:$rigLabel"
	rigAssert "$rigKind: no @here, no addressee line, no member-message author line" \
		"$( LC_ALL=C grep -c -e '@here' -e '^→' -e '\*_' "$rigPost" )" 0
done
rigKindsTo="$( date +%s )"
rigAssert "the fields the caller gave fill their slots" "$( rigCount "$rigTmp/k-end/000001" '🤖 rig-cli' )" 1
rigAssert "a given tokens field reads as in, cache and out" "$( rigCount "$rigTmp/k-end/000001" '🪙 in 1.1K · cache 500 · out 1.4K (incl. 1 sub-session)' )" 1
rigAssert "a line whose slots are all empty is left out" "$( cat "$rigTmp/k-error/000001" "$rigTmp/k-end/000001" | LC_ALL=C grep -c -e ' — ' -e 'ended:' -e 'timed out' )" 0
rigAssert "an empty field on a kept line is left out, its label with it" "$( rigCount "$rigTmp/k-end/000001" '🏁 run end · succeeded' )" 1
rigAssert "no field anywhere reads as a placeholder" "$( cat "$rigTmp"/k-*/000001 | LC_ALL=C grep -c -e ': -$' -e ': - ' -e ' -$' )" 0
rigAssert "a line whose first field is empty opens with the next one, not its separator" \
	"$( rigRender start "$rigTmp/k-sep" /dev/null runs=native wait=true dispatch=none ; sed -n '3,4p' "$rigTmp/k-sep/000001" | LC_ALL=C tr '\n' '|' )" 'runs: native · wait: true · dispatch: `none`|'
rigAssert "a value given as - is no value" "$( rigRender end "$rigTmp/k-dash" /dev/null outcome=- exit-code=0 ; sed -n 2p "$rigTmp/k-dash/000001" )" '🏁 run end · exit 0'
## The first post of a thread, by the spawn that starts the session: the session's block, with
## only what is the session's, then that spawn's own start entry, a run block as any other's.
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
rigAssert "its short text names both boxes" "$( cat "$rigTmp/k-root/000001.text" )" 'session 154edb9e, magic-tester (run abcdef01) · 4 lines'
## The session thread as a link, where the spawn gives one: the link to the thread's root in
## the team's conversation, and no id beside it.
rigAssert "a root whose session thread is given as a link shows the link, and no id" \
	"$( rigRender start "$rigTmp/k-link" /dev/null started-by=magic-tester session-id=154edb9e session-thread=- session-thread-link=https://rig.slack.com/archives/CRIG/p12 ; sed -n 2p "$rigTmp/k-link/000001" )" \
	'🚀 session start — by *magic-tester* · <https://rig.slack.com/archives/CRIG/p12|🧵 thread>'
## The three workspaces of a run: the one it runs in is its `workspace`, and the member's and the
## paying one are context of their own, given by the caller only where they are another.
rigAssert "a start whose member is set up elsewhere and which is paid from elsewhere says both workspaces, after where it runs" \
	"$( rigRender start "$rigTmp/k-ws-both" /dev/null cli=rig-cli host=rig-host workspace=rig-ws member-workspace=rig-ws-member paying-workspace=rig-ws-paying ; LC_ALL=C grep '^~ ' "$rigTmp/k-ws-both/000001" | LC_ALL=C tr '\n' '|' )" \
	"~ 🖥 rig-host / rig-ws · member's: rig-ws-member · paying: rig-ws-paying|"
rigAssert "the same as plain text: one line" \
	"$( LC_ALL=C grep -e '^🖥 ' "$rigTmp/k-ws-both/000001.plain.001" | LC_ALL=C tr '\n' '|' )" \
	"🖥 rig-host / rig-ws · member's: rig-ws-member · paying: rig-ws-paying|"
rigAssert "one given as - is not shown, its label with it" \
	"$( rigRender start "$rigTmp/k-ws-paying" /dev/null cli=rig-cli host=rig-host workspace=rig-ws member-workspace=- paying-workspace=rig-ws-paying ; LC_ALL=C grep -e '^🖥 ' "$rigTmp/k-ws-paying/000001.plain.001" | LC_ALL=C tr '\n' '|' )" \
	"🖥 rig-host / rig-ws · paying: rig-ws-paying|"
rigAssert "both given as -, the three being one: the run says its workspace once, and no line of theirs is left" \
	"$( rigRender start "$rigTmp/k-ws-one" /dev/null cli=rig-cli host=rig-host workspace=rig-ws member-workspace=- paying-workspace=- ; LC_ALL=C grep -e '^🖥 ' "$rigTmp/k-ws-one/000001.plain.001" | LC_ALL=C tr '\n' '|' )" \
	"🖥 rig-host / rig-ws|"
## A spawn that joins: its own start entry alone, a reply, with the session it joined.
rigRender start "$rigTmp/k-join" /dev/null cli=grok runs=harness tier=fast started-by=- session-id=- session-thread=- joined-session=154edb9e parent-spawn-id=3f2488f9 tracking-name=rig-track
rigAssert "one that joins posts its run block alone: no session block, the session it joined, its own cli and tier" \
	"$( rigMask < "$rigTmp/k-join/000001" | LC_ALL=C tr '\n' '|' )" \
	'BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <date {date_short_pretty} at {time}>|▶️ run start · joined `154edb9e`|🤖 grok · runs: harness · tier: fast|~ parent: `3f2488f9` · tracking: `rig-track`|'
rigAssert "a parent or tracking name that differs from the session is kept" \
	"$( sed -n 4p "$rigTmp/k-join/000001" )" '~ parent: `3f2488f9` · tracking: `rig-track`'
printf '%s\n' '2030-01-01T00:09:00Z TOOL Read path=/x/only.md -> ok 10B/1L 1ms' > "$rigTmp/lines.nowhat"
rigRender activity "$rigTmp/k-nowhat" "$rigTmp/lines.nowhat"
rigAssert "no box without a line in it: the activity block, its line left out, has none" \
	"$( LC_ALL=C tr '\n' '|' < "$rigTmp/k-nowhat/000001" )" 'BOX [bust_in_silhouette] magic-tester | <!date^1893456540^{date_short_pretty} at {time}|2030-01-01 00:09 UTC>|📖 Read `x/only.md` → 10 B|'
for rigGone in state review dismissed nonesuch ; do
	rigNoneRc=0 ; rigRender "$rigGone" "$rigTmp/k-$rigGone" /dev/null || rigNoneRc=$?
	rigAssert "a kind the template has no block for renders nothing: $rigGone" "$rigNoneRc:$( rigPostCount "$rigTmp/k-$rigGone" )" 3:0
done
mkdir -p "$rigTmp/k-nosession"
AgentsEventTrackPostRender error magic-tester "" "$rigTmp/k-nosession" /dev/null what=x
rigAssert "no session: the system box's subtitle is its date alone, and its plain-text header leaves the session out" \
	"$( rigBoxes "$rigTmp/k-nosession/000001.blocks" | sed -n 1p | rigMask ):$( head -1 "$rigTmp/k-nosession/000001.plain.001" )" 'BOX [gear] system | <date {date_short_pretty} at {time}>:⚙️ system'

## ---------------------------------------------------------------------------
echo "-- a box is the approved structure: a full-width container, a rich_text title, one date under it --"
## ---------------------------------------------------------------------------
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
	"$( cat "$rigTmp/flat.start" "$rigTmp/flat.root" "$rigTmp/flat.error" "$rigTmp/flat.member" | LC_ALL=C grep -e '\.rich_text_title\..*\.text=' | LC_ALL=C grep -c '[^ -~]' )" 0
rigSubtitle(){ LC_ALL=C sed -n 's/^blocks\.0\.subtitle\.text=//p' "$1" ; }
rigAssert "a session box's subtitle: when, one date as {ago}, its fallback the UTC date and time, and no member" \
	"$( rigSubtitle "$rigTmp/flat.root" | LC_ALL=C grep -c -E '^<!date\^[0-9]+\^\{ago\}\|[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2} UTC>$' )" 1
rigAssert "a run box's subtitle: one date as {date_short_pretty} at {time}" \
	"$( rigSubtitle "$rigTmp/flat.start" | LC_ALL=C grep -c -E '^<!date\^[0-9]+\^\{date_short_pretty\} at \{time\}\|[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2} UTC>$' )" 1
rigAssert "a system box's subtitle: the run it is about beside it, then one date as {date_short_pretty} at {time}" \
	"$( rigSubtitle "$rigTmp/flat.error" | LC_ALL=C grep -c -E '^run `abcdef01` · <!date\^[0-9]+\^\{date_short_pretty\} at \{time\}\|[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2} UTC>$' )" 1
rigAssert "a member box's subtitle: one date as {date_short_pretty} at {time}, the time of its first line" \
	"$( rigSubtitle "$rigTmp/flat.member" )" '<!date^1893456540^{date_short_pretty} at {time}|2030-01-01 00:09 UTC>'
rigAssert "one date in a subtitle, never a range" \
	"$( for rigOne in start error member ; do rigSubtitle "$rigTmp/flat.$rigOne" | LC_ALL=C grep -o '<!date' | LC_ALL=C awk 'END { printf "%d ", NR ; }' ; done )" '1 1 1 '
rigKindAt="$( rigSubtitle "$rigTmp/flat.start" | LC_ALL=C sed -n 's/.*<!date^\([0-9]*\)^.*/\1/p' )"
rigAssert "a kind's own line is of the moment the post is made: that is its box's date" \
	"$( [ -n "$rigKindAt" ] && [ "$rigKindAt" -ge "$rigKindsFrom" ] && [ "$rigKindAt" -le "$rigKindsTo" ] && printf now || printf 'not now: %s' "$rigKindAt" )" now
. "$rigLib/slack/AgentsTools.SlackDate.include"
rigAssert "the date is the shared helper's: its moment and its UTC fallback, in the subject's own format" \
	"$( rigSubtitle "$rigTmp/flat.member" | LC_ALL=C sed 's/\^{[^|]*|/^|/' )" "$( AgentsToolsSlackDateToken 1893456540 date-time | LC_ALL=C sed 's/\^{[^|]*|/^|/' )"
rigAssert "both date formats are the template's own lines, to change there" \
	"$( LC_ALL=C grep -c -x -F -e '{{date-format}}{date_short_pretty} at {time}' -e '{{date-format}}{ago}' "$rigTemplate" )" 4
printf '%s\n' 'housekeeping: a line with no time' > "$rigTmp/lines.notime"
rigRender feed "$rigTmp/k-notime" "$rigTmp/lines.notime"
rigAssert "no date, no subtitle: a box whose first line has no time has none" \
	"$( LC_ALL=C tr '\n' '|' < "$rigTmp/k-notime/000001" ):$( rigFlat "$rigTmp/k-notime/000001.blocks" | LC_ALL=C grep -c 'subtitle' )" 'BOX [gear] system|• housekeeping: a line with no time|:0'
rigLongName="$( LC_ALL=C awk 'BEGIN { for ( n = 1 ; n <= 14 ; n++ ) printf "long-name-" ; }' )"
mkdir -p "$rigTmp/k-longname"
AgentsEventTrackPostRender notice "$rigLongName" "$rigRenderSid" "$rigTmp/k-longname" /dev/null what=x
rigAssert "a subtitle is at most 150 characters, never cut inside its date: a name however long is its box's title, its subtitle the date" \
	"$( rigBoxes "$rigTmp/k-longname/000001.blocks" | sed -n 1p | rigMask ):$( [ "$( rigTextMax "$rigTmp/k-longname/000001.blocks" subtitle )" -le 150 ] && printf within || printf over )" "BOX [bust_in_silhouette] $rigLongName (run \`abcdef01\`) | <date {date_short_pretty} at {time}>:within"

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
	"$( sed -n '2,$p' "$rigTmp/k-ctx-end/000001" | LC_ALL=C tr '\n' '|' ):$( LC_ALL=C grep -c -e '&lt;!date' "$rigTmp/k-ctx-end/000001" )" \
	'🏁 run end · succeeded|🤖 rig-cli · armed: no|~ ended: <!date^1893456000^{date_num} {time}|2030-01-01 00:00 UTC>|:0'
rigRender error "$rigTmp/k-ctx-error" /dev/null what=rig-what detail=rig-detail host=rig-host at=rig-at
rigAssert "an error: where and when are its context" "$( sed -n '2,$p' "$rigTmp/k-ctx-error/000001" | LC_ALL=C tr '\n' '|' )" '⛔ error: rig-what — rig-detail|~ 🖥 rig-host · at: rig-at|'
rigAssert "a kind with no secondary detail given has no context child" "$( rigFlat "$rigTmp/k-handback/000001.blocks" | LC_ALL=C grep -c -e '=context$' )" 0

echo "-- every post carries a short text beside its boxes --"
rigAssert "the boxes' titles as plain text, then how many lines" \
	"$( cat "$rigTmp/k-start/000001.text" ):$( cat "$rigTmp/k-handback/000001.text" ):$( cat "$rigTmp/k-ctx/000001.text" ):$( cat "$rigTmp/k-nowhat/000001.text" )" \
	'magic-tester (run abcdef01) · 2 lines:magic-tester (run abcdef01) · 1 line:system · 3 lines:magic-tester · 1 line'
rigAssert "the template's own line, to change there" "$( LC_ALL=C grep -c -x -F -e '[[{{subjects}}]][[ · {{line-count}}]]' "$rigTemplate" )" 1

## ---------------------------------------------------------------------------
echo "-- every operation renders as one line by its own template --"
## ---------------------------------------------------------------------------
rigOps="$rigTmp/ops"
cat > "$rigOps" <<'RIG_OPS_EOF'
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
rigRender feed "$rigTmp/k-ops" "$rigOps"
rigPost="$rigTmp/k-ops/000001"
rigAssert "the operations make one post" "$( rigPostCount "$rigTmp/k-ops" )" 1
rigOpsCount=0
while IFS= read -r rigWant ; do
	[ -n "$rigWant" ] || continue
	rigOpsCount=$(( rigOpsCount + 1 ))
	rigAssert "renders: $rigWant" "$( rigCount "$rigPost" "$rigWant" )" 1
done <<'RIG_WANT_EOF'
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
rigAssert "one line per operation, a call and its message events one line, nothing else: no empty line either" \
	"$( LC_ALL=C grep -c -v -e '^BOX ' "$rigPost" )" "$rigOpsCount"
rigAssert "a comment shows once, not again on the next line that has the same" "$( LC_ALL=C grep -c -F 'Syntax check' "$rigPost" )" 1
## A member's own lines and the lines about that member's run are two subjects: each its own box.
rigAssert "one box per run of a subject: a new one each time the subject changes, a run of the same subject in one, the immediate operations too" \
	"$( rigHeaders "$rigPost" | LC_ALL=C awk '{ print $2 ; }' | LC_ALL=C tr '\n' ' ' ):$( rigFlat "$rigPost.blocks" | LC_ALL=C grep -c -x -E 'blocks\.[0-9]+\.type=container' )" \
	"[bust_in_silhouette] [bust_in_silhouette] [bust_in_silhouette] [gear] [bust_in_silhouette] [bust_in_silhouette] [bust_in_silhouette] [bust_in_silhouette] :8"
rigAssert "the boxes about the member's run and the boxes of its own lines alternate: run boxes are the 2nd, 6th and 8th" \
	"$( rigHeaders "$rigPost" | LC_ALL=C awk '{ printf "%s", ( index( $0, "(run " ) > 0 ? "R" : ( $2 == "[gear]" ? "S" : "M" ) ) ; } END { print "" ; }' )" "MRMSMRMR"
rigAssert "a member box names the member; its subtitle is one date, the time of its first line, never a span" \
	"$( sed -n 1p "$rigPost" )" 'BOX [bust_in_silhouette] magic-tester | <!date^1893456060^{date_short_pretty} at {time}|2030-01-01 00:01 UTC>'
rigAssert "a run box names the member and its run; its subtitle is one date" \
	"$( rigCount "$rigPost" 'BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <!date^1893456075^{date_short_pretty} at {time}|2030-01-01 00:01 UTC>' )" 1
rigAssert "the handback, both dismissals, the model, the restart and the start, in a row, share one run box, its date their first's" \
	"$( rigCount "$rigPost" 'BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <!date^1893456123^{date_short_pretty} at {time}|2030-01-01 00:02 UTC>' ):$( LC_ALL=C awk '/^BOX / { on = ( index( $0, "^1893456123^" ) > 0 ) ; next ; } on { n++ ; } END { print n + 0 ; }' "$rigPost" )" 1:6
rigAssert "the box sets a block apart: no block outside one, no odd child, no divider, no quote bar, no empty line" "$( rigShape "$rigPost.blocks" )" 0:0:0:0:0
rigAssert "each box's lines are one section, a line break between them" \
	"$( rigFlat "$rigPost.blocks" | LC_ALL=C grep -c -E '^blocks\.[0-9]+\.child_blocks=\[1$' ):$( rigFlat "$rigPost.blocks" | LC_ALL=C grep -c -F 'blocks.0.child_blocks.0.text.text=📖 Read `magic-team.armed.md` · lines 1–200 → 20 KB\n🔍 Grep `review-by` in `myx.distro-agents/sh-lib` → 31 lines\n' )" 8:1
## A post's plain-text rendering. Empty lines, then misplaced lines: a header after a non-empty line, or anything but a header after an empty one.
rigBlankCheck(){ LC_ALL=C awk '{ head = ( $0 ~ /^(👤 |🧵 session |⚙️ system)/ ) ; } NR == 1 && ! head { bad++ ; } NR > 1 && head != ( prev == "" ) { bad++ ; } $0 == "" { blank++ ; } { prev = $0 ; } END { print blank + 0 ":" bad + 0 ; }' "$1" ; }
rigAssert "as plain text: an empty line before every header but the first, and nowhere else" \
	"$( rigBlankCheck "$rigPost.plain.001" ):$( rigPlainHeaders "$rigPost.plain.001" | LC_ALL=C awk 'END { print NR - 1 ; }' )" "7:0:7"
rigAssert "as plain text: a header keeps its block's span, the first and the last time" \
	"$( sed -n 1p "$rigPost.plain.001" )" '👤 *magic-tester* · <!date^1893456060^{time_secs}|00:01:00 UTC>–<!date^1893456074^{time_secs}|00:01:14 UTC>'

echo "-- no code block and no raw transcript line in any post --"
rigAssert "no code fence" "$( LC_ALL=C grep -c -F '```' "$rigPost" )" 0
rigAssert "no transcript line as it came" "$( LC_ALL=C grep -c -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z ' "$rigPost" )" 0
rigAssert "no raw KIND key=val text" \
	"$( LC_ALL=C grep -c -E '(TOOL|ROUND|MSG-OUT|WAIT-RESULT|ASK|ANSWER|SPAWN|HANDBACK|MODEL|START|END|ERROR|RESULT|NOTE|REVIEW|VERDICT|FINAL|RESTART|ENDING) [a-z_-]+=' "$rigPost" )" 0
rigAssert "no body line, no size or outcome token, no message tool's own arguments" \
	"$( LC_ALL=C grep -c -E -e '^> ' -e '[0-9]+B/[0-9]+L' -e ' -> (ok|error|refused)' -e 'secret-ish' "$rigPost" )" 0

## ---------------------------------------------------------------------------
echo "-- values are redacted as the transcript redacts them, and escaped --"
## ---------------------------------------------------------------------------
cat > "$rigTmp/lines.redact" <<'RIG_REDACT_EOF'
2030-01-01T00:03:00Z TOOL execute cmd="export GH_TOKEN=ghp_abcdefghijklmnopqrstuvwxyz0123 && make" -> ok 3B/1L 1s
2030-01-01T00:03:01Z TOOL SendMessage to=magic-coordinator -> ok 3B/1L 1s
2030-01-01T00:03:01Z MSG-OUT to=magic-coordinator
> token xoxb-123456789012-abcdefghijkl <!here> <@U123> & `code` here
2030-01-01T00:03:02Z TOOL Read path=/x/we`ird<name>.md -> ok 3B/1L 1ms
RIG_REDACT_EOF
rigRender refusal "$rigTmp/k-redact" "$rigTmp/lines.redact" what=x reason='curl -H "Authorization: Bearer abc.def.ghi" with sk-abcdefghijklmnopqrstuvwxyz'
rigPost="$rigTmp/k-redact/000001"
rigAssert "no token is left: in an argument, a message body, a given field" \
	"$( LC_ALL=C grep -c -e 'ghp_abc' -e 'xoxb-1234' -e 'abc.def.ghi' -e 'sk-abcdef' "$rigPost" )" 0
rigAssert "each one reads [redacted], the name or scheme before it kept" \
	"$( rigCount "$rigPost" '💻 execute `export GH_TOKEN=[redacted] &amp;&amp; make` → exit 0 · 1 s' ):$( rigCount "$rigPost" 'reason: curl -H "Authorization: Bearer [redacted]" with [redacted]' )" 1:1
rigAssert "Slack's control characters are escaped, so nothing mentions anyone, and a backtick on a plain line stays a backtick" \
	"$( rigCount "$rigPost" '✉️ SendMessage → *magic-coordinator*: "token [redacted] &lt;!here&gt; &lt;@U123&gt; &amp; `code` here"' )" 1
rigAssert "a backtick in a value inside a code span of the template is U+02CB there, so the span stays whole and reads as written" "$( rigCount "$rigPost" '📖 Read `weˋird&lt;name&gt;.md` → 3 B' )" 1
rigAssert "the plain-text rendering holds the same two lines, escaped the same once" \
	"$( rigCount "$rigPost.plain.001" '✉️ SendMessage → *magic-coordinator*: "token [redacted] &lt;!here&gt; &lt;@U123&gt; &amp; `code` here"' ):$( rigCount "$rigPost.plain.001" '📖 Read `weˋird&lt;name&gt;.md` → 3 B' )" 1:1
rigAssert "nothing is sent as %60, and nothing is escaped twice: in the boxes, the notification text and the plain text" \
	"$( cat "$rigPost.blocks" "$rigPost.text" "$rigPost".plain.* | LC_ALL=C grep -c -e '%60' -e '&amp;amp;' -e '&amp;lt;' -e '&amp;gt;' )" 0
## A start post, with no operation: a task text with backticks reads as written, a value in a
## code span keeps the span whole, a title holds its value as it is, each escaped once.
: > "$rigTmp/lines.ticks"
rigRender start "$rigTmp/k-ticks" "$rigTmp/lines.ticks" started-by=magic-tester 'session-id=ab`c&d' 'what=rig & <what> `w`' 'task-text=No operation lists open `warning-*` items & <none>' 'routine=ro`ut&ine'
rigTicks="$rigTmp/k-ticks/000001"
rigAssert "a task text with backticks in a start post reads as written, its control characters escaped once" "$( rigCount "$rigTicks" 'No operation lists open `warning-*` items &amp; &lt;none&gt;' )" 1
rigAssert "a given value on a plain line keeps its backticks" "$( rigCount "$rigTicks" '▶️ run start — rig &amp; &lt;what&gt; `w`' )" 1
rigAssert "a given value inside a code span has U+02CB for its backtick, its control characters escaped once" "$( rigCount "$rigTicks" 'routine: `roˋut&amp;ine`' )" 1
rigAssert "a title is rich text: a value in its code span is sent as it is, backtick and ampersand" "$( LC_ALL=C grep -c -F '{"type":"text","text":"ab`c&d","style":{"code":true}}' "$rigTicks.blocks" )" 1
rigAssert "the plain-text rendering escapes for its own form: its header's code span whole, the same lines under it" \
	"$( rigCount "$rigTicks.plain.001" '🧵 session `abˋc&amp;d`' ):$( rigCount "$rigTicks.plain.001" 'No operation lists open `warning-*` items &amp; &lt;none&gt;' ):$( rigCount "$rigTicks.plain.001" 'routine: `roˋut&amp;ine`' )" 1:1:1
rigAssert "the notification text names the boxes by their titles, a backtick as it is and a control character escaped once" "$( cat "$rigTicks.text" )" 'session ab`c&amp;d, magic-tester (run abcdef01) · 4 lines'
rigAssert "nothing of the start post is sent as %60, and nothing is escaped twice" "$( cat "$rigTicks.blocks" "$rigTicks.text" "$rigTicks".plain.* | LC_ALL=C grep -c -e '%60' -e '&amp;amp;' -e '&amp;lt;' -e '&amp;gt;' )" 0
rigAssert "the operations given to a kind follow its own box" "$( rigHeaders "$rigPost" | LC_ALL=C awk '{ print $2 ; }' | LC_ALL=C tr '\n' ' ' )" "[gear] [bust_in_silhouette] "
rigAssert "what is sent is JSON all the same: a quote and a backslash in a value are escaped in it" \
	"$( printf '%s\n' '2030-01-01T00:03:05Z NOTE by=magic-tester' '> say "hi" and c:\dir\new' > "$rigTmp/lines.json" ; rigRender feed "$rigTmp/k-json" "$rigTmp/lines.json" ; sed -n 2p "$rigTmp/k-json/000001" ):$( LC_ALL=C grep -c -F 'say \"hi\" and c:\\dir\\new' "$rigTmp/k-json/000001.blocks" )" \
	'🗒️ note by *magic-tester*: "say "hi" and c:\dir\new":1'

## ---------------------------------------------------------------------------
echo "-- one post holds several subjects' blocks, a header each time the subject changes --"
## ---------------------------------------------------------------------------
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
rigPost="$rigTmp/k-blocks/000001"
rigAssert "one post: no split on a change of member or subject" "$( rigPostCount "$rigTmp/k-blocks" )" 1
rigAssert "one container per run of a subject, in order: the same member again after another member, the member's run and the system" \
	"$( rigFlat "$rigPost.blocks" | LC_ALL=C grep -c -x -E 'blocks\.[0-9]+\.type=container' ):$( rigHeaders "$rigPost" )" "7:$( printf '%s\n' \
		'BOX [bust_in_silhouette] magic-tester | <!date^1893456240^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>' \
		'BOX [bust_in_silhouette] magic-coordinator | <!date^1893456241^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>' \
		'BOX [bust_in_silhouette] magic-tester | <!date^1893456242^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>' \
		'BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <!date^1893456243^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>' \
		'BOX [bust_in_silhouette] magic-tester | <!date^1893456244^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>' \
		'BOX [gear] system' \
		'BOX [bust_in_silhouette] magic-tester | <!date^1893456245^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>' )"
rigAssert "each box's lines are its block's, in the order given" \
	"$( LC_ALL=C awk '/^BOX / { printf "%s|", $2 ; next ; } { printf "%s ", $1 ; } END { print "" ; }' "$rigPost" )" \
	'[bust_in_silhouette]|📖 [bust_in_silhouette]|🗒️ [bust_in_silhouette]|🗒️ [bust_in_silhouette]|⚖️ [bust_in_silhouette]|📁 [gear]|• [bust_in_silhouette]|📖 📖 ⛔ '
rigAssert "each box stands for its block: no block outside one, no odd child, no divider, no quote bar, no empty line" "$( rigShape "$rigPost.blocks" )" 0:0:0:0:0
rigAssert "the post's short text names its boxes, each once, and counts its lines" "$( cat "$rigPost.text" )" 'magic-tester, magic-coordinator, magic-tester (run abcdef01), system · 9 lines'
rigAssert "as plain text each block stands apart: an empty line before every header but the first, and nowhere else" "$( rigBlankCheck "$rigPost.plain.001" )" "6:0"
rigAssert "a by= naming no member of the team stays in the post's member's box" \
	"$( LC_ALL=C awk '/^BOX / { header = $0 ; next ; } index( $0, "by *tooling*" ) > 0 { print header ; }' "$rigPost" )" 'BOX [bust_in_silhouette] magic-tester | <!date^1893456242^{date_short_pretty} at {time}|2030-01-01 00:04 UTC>'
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
rigAssert "the same as plain text, as it was: headers with their spans, an empty line between blocks" \
	"$( rigMask < "$rigTmp/k-close/000001.plain.001" | LC_ALL=C tr '\n' '|' | LC_ALL=C sed 's/|$//' )" \
	'⚙️ system · run `abcdef01`|📋 rig-close||👤 *magic-tester* · <date {time_secs}>|⏳ Wait → TIMEOUT 455 s · 7 m 34 s||👤 *magic-tester* (run `abcdef01`) · <date {time_secs}>–<date {time_secs}>|🛑 dismissed `rig-item` by *magic-coordinator*: review-wait-expired|⏳ Wait → DISMISSED by *tooling*: "review-wait-expired" · 424 ms|🏁 run end · succeeded · exit 0'

## ---------------------------------------------------------------------------
echo "-- the agent's own description leads the line, and a command reads without its boilerplate --"
## ---------------------------------------------------------------------------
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
while IFS= read -r rigWant ; do
	[ -n "$rigWant" ] || continue
	rigAssert "renders: $rigWant" "$( cat "$rigTmp/k-intent"/?????? | LC_ALL=C grep -c -x -F -- "$rigWant" )" 1
done <<'RIG_INTENT_WANT_EOF'
💻 Reading the task item — execute `DistroAgentsItems --get-board-item magic-tester task-x.md` → exit 0 · 64 ms
💻 execute `DistroAgentsKnowledge --member-help magic-tester` → exit 0 · 60 ms
📚 Checking the board rules — Skill `magic-team` · `magic-team.armed.md` → 5.6 KB
🚀 Spawn the README keeper — Agent spawn → *keeper-myx* (session 7f12abcd…) · started
⛔ Ask the owner — SendMessage `human-owner`: "Blocked on the registry, need your call." → error: ERROR: the send failed (rc=1) and nothing was posted.
✉️ SendMessage → *human-owner*: "First real line of the body."
🔧 Writing the tests — TodoWrite → ok
💻 execute `DistroSystemContext --distro-from-source` → exit 0 · 5 ms
RIG_INTENT_WANT_EOF

## ---------------------------------------------------------------------------
echo "-- every tool's own description leads its line, ahead of the model's text --"
## ---------------------------------------------------------------------------
## Each line is made by the transcript's own formatter from a served call carrying a
## description, the model's text before it given too: for every tool on the floor, and the
## server's own execute, the description is what leads. Names from the mirror.
rigFloorNames="$( bash "$rigLib/harness/AgentsHarnessMcpMirror.sh" 2>/dev/null | LC_ALL=C grep -o '{"name":"[A-Za-z]*"' | sed 's/.*"name":"//; s/"$//' ) execute"
: > "$rigTmp/lines.every"
rigEveryTotal=0
for rigName in $rigFloorNames ; do
	rigEveryTotal=$(( rigEveryTotal + 1 ))
	printf '%s' '{"description":"Intent for '"$rigName"'"}' | STL_TS="2030-01-01T00:10:00Z" STL_TOOL="mcp__myx_distro__$rigName" STL_OUTCOME=ok STL_BYTES=10 STL_LINES=1 STL_COMMENT='RIG model text' \
		LC_ALL=C awk -v stlStandalone=tool -f "$rigLib/transcript/AgentsSessionTranscriptFormat.awk" >> "$rigTmp/lines.every"
done
rigRender feed "$rigTmp/k-every" "$rigTmp/lines.every"
rigEveryLed=0
for rigName in $rigFloorNames ; do
	if [ "$( cat "$rigTmp/k-every"/?????? | LC_ALL=C grep -c -F -- "Intent for $rigName — " )" = 1 ] ; then rigEveryLed=$(( rigEveryLed + 1 )) ; else printf '        not led: %s\n' "$rigName" ; fi
done
rigAssert "every tool's line leads with its own description (read from the floor, so never vacuous)" \
	"$rigEveryLed:$( [ "$rigEveryTotal" -gt 20 ] && echo floor-read )" "$rigEveryTotal:floor-read"
rigAssert "and the model's text before the call is on none of them" "$( cat "$rigTmp/k-every"/?????? | LC_ALL=C grep -c -F 'RIG model text' )" 0
rigAssert "a read line, exactly: the description, then the tool" "$( cat "$rigTmp/k-every"/?????? | LC_ALL=C grep -c -x -F '📖 Intent for Read — Read → 10 B' )" 1
## A checklist call with no description: its item in progress leads its line, ahead of the
## model's text, for the native TodoWrite and for CheckList, its counterpart the floor serves.
: > "$rigTmp/lines.todo"
for rigName in TodoWrite mcp__myx_distro__CheckList ; do
	printf '%s' '{"todos":[{"content":"Run it","status":"pending","activeForm":"Running it"},{"content":"Check '"$rigName"'","status":"in_progress","activeForm":"Checking '"$rigName"'"}]}' \
		| STL_TS="2030-01-01T00:11:00Z" STL_TOOL="$rigName" STL_OUTCOME=ok STL_BYTES=10 STL_LINES=1 STL_COMMENT='RIG model text' \
		LC_ALL=C awk -v stlStandalone=tool -f "$rigLib/transcript/AgentsSessionTranscriptFormat.awk" >> "$rigTmp/lines.todo"
done
rigRender feed "$rigTmp/k-todo" "$rigTmp/lines.todo"
rigAssert "a TodoWrite line leads with its item in progress" "$( cat "$rigTmp/k-todo"/?????? | LC_ALL=C grep -c -F -- 'Checking TodoWrite — ' )" 1
rigAssert "a CheckList line leads with its item in progress" "$( cat "$rigTmp/k-todo"/?????? | LC_ALL=C grep -c -F -- 'Checking mcp__myx_distro__CheckList — ' )" 1
rigAssert "and the model's text before the call is on neither" "$( cat "$rigTmp/k-todo"/?????? | LC_ALL=C grep -c -F 'RIG model text' )" 0

## ---------------------------------------------------------------------------
echo "-- a Wait says how it resolved, from whom, and what it waited on where that changed --"
## ---------------------------------------------------------------------------
## The author line of a member send in its two forms: a name said once, where the member's alias
## is its own name, and name and alias, where the alias is another word.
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
while IFS= read -r rigWant ; do
	[ -n "$rigWant" ] || continue
	rigAssert "renders: $rigWant" "$( cat "$rigTmp/k-wait"/?????? | LC_ALL=C grep -c -x -F -- "$rigWant" )" 1
done <<'RIG_WAIT_WANT_EOF'
⏳ Wait → RECEIVED from *magic-devops*: "Handback  the &lt;b&gt; check, see the board" (+1 more) · on: magic-team, ask:2dc1d732 · 30.0 s
⏳ Wait → answered YES from *human-owner*: "1. recheck" · 10.0 s
⏳ Wait → TIMEOUT 5 s · on: +thread +DM reply −magic-team −ask:2dc1d732 · 5.0 s
⏳ Wait → DISMISSED by *magic-coordinator* · 1.0 s
⏳ Wait → DISMISSED by *tooling*: "review-wait-expired: no verdict within 3600s" · 1.0 s
RIG_WAIT_WANT_EOF
rigAssert "no member-send author line and no raw Slack link reach a post" "$( cat "$rigTmp/k-wait"/* | LC_ALL=C grep -c -e '\[sender:' -e '\*_' -e 'https://example' )" 0
## A feed post's session keeps its last set, so the next post shows a Wait's set only where it changed.
mkdir -p "$rigRenderWs/.local/agents/sessions/$rigRenderSid"
rigRender feed "$rigTmp/k-wait" "$rigTmp/lines.wait"
rigAssert "a feed post leaves its session's last Wait set beside its feed" "$( cat "$rigRenderWs/.local/agents/sessions/$rigRenderSid/event-track.wait-on" )" 'thread|DM reply'
printf '%s\n' '2030-01-01T00:09:00Z TOOL Wait sources="slack:CRIG:1791524999.000001:conversation slack:DRIG:1791524999.000001" -> ok 60B/1L 2.0s' \
	'2030-01-01T00:09:01Z TOOL Wait sources="slack:CRIG:1791524999.000001:conversation inbox:magic-tester" -> ok 60B/1L 2.0s' > "$rigTmp/lines.wait2"
rigRender feed "$rigTmp/k-wait2" "$rigTmp/lines.wait2"
rigAssert "the next post: the same set says nothing, a changed one only the change" \
	"$( LC_ALL=C grep '^⏳' "$rigTmp/k-wait2/000001" | LC_ALL=C tr '\n' '|' )" '⏳ Wait · 2.0 s|⏳ Wait · on: +inbox −DM reply · 2.0 s|'
rigRender activity "$rigTmp/k-wait3" "$rigTmp/lines.wait2" what=x
rigAssert "only a feed post reads or keeps it: any other shows its first Wait's set whole" \
	"$( LC_ALL=C grep -c -F '⏳ Wait · on: thread, DM reply · 2.0 s' "$rigTmp/k-wait3/000001" ):$( cat "$rigRenderWs/.local/agents/sessions/$rigRenderSid/event-track.wait-on" )" '1:thread|inbox'
rm -rf "$rigRenderWs/.local/agents"
## A question that came back to its asker is no answer, by the word now (RETURNED) and by the
## word before it (UNCLASSIFIED): a transcript written before the change still renders as
## received, never as answered.
for rigWord in RETURNED UNCLASSIFIED YES ; do
	printf '%s\n' '2030-01-01T00:09:10Z TOOL Wait sources="ask:2dc1d732-8ee1-4438-94e7-9d8148c8e71b" -> ok 300B/6L 4.0s' '2030-01-01T00:09:10Z WAIT-RESULT' \
		'> WAIT-RESULT: RECEIVED' '> 1791523580.607129 | U0RIGOWNER | which one is faster?' '> ASK-RESULT: RECEIVED' "> VERDICT: $rigWord" > "$rigTmp/lines.returned"
	rigRender activity "$rigTmp/k-returned" "$rigTmp/lines.returned" what=x
	rigWant='⏳ Wait → RECEIVED from *human-owner*: "which one is faster?" · on: ask:2dc1d732 · 4.0 s'
	[ "$rigWord" != "YES" ] || rigWant='⏳ Wait → answered YES from *human-owner*: "which one is faster?" · on: ask:2dc1d732 · 4.0 s'
	rigAssert "a Wait whose ask said VERDICT: $rigWord renders: $rigWant" "$( LC_ALL=C grep '^⏳' "$rigTmp/k-returned/000001" )" "$rigWant"
done

## ---------------------------------------------------------------------------
echo "-- Slack's limits hold, fixed in code, and nothing is cut inside a line or a date token --"
## ---------------------------------------------------------------------------
## The characters of a file as Slack counts a message's text: bytes less UTF-8 continuation
## bytes, a character outside the BMP twice (UTF-16), the last newline not part of the text.
rigChars(){ LC_ALL=C awk '{ line = $0 ; gsub( /[\200-\277]/, "", line ) ; astral = gsub( /[\360-\367]/, "", line ) ; n += length( line ) + 2 * astral + 1 ; } END { print n - 1 ; }' "$1" ; }
## The operations a rendering names, in order: a read as its number, a verdict as v and its number.
rigOpsOf(){ LC_ALL=C awk 1 "$@" | LC_ALL=C grep -o -e 'file-number-[0-9]*' -e 'rig-item-[0-9]*' | LC_ALL=C sed -e 's/^file-number-0*//' -e 's/^rig-item-0*/v/' | LC_ALL=C tr '\n' ' ' ; }
rigLongCount=300
rigLong="$rigTmp/lines.long"
## Long file names: a line shows a path by its file name alone, and the plain text must need more than two posts of 8192 characters.
LC_ALL=C awk -v total="$rigLongCount" 'BEGIN { for ( n = 1 ; n <= total ; n++ ) { printf "2030-01-01T00:%02d:%02dZ TOOL Read path=/a/long/enough/path/file-number-%03d-named-long-enough-for-three-plain-text-posts.md -> ok 10B/1L 1ms\n", 5 + int( n / 60 ), n % 60, n ; if ( n % 25 == 0 ) printf "2030-01-01T00:%02d:%02dZ VERDICT item=rig-item-%03d by=magic-tester text=\"accepted\"\n", 5 + int( n / 60 ), n % 60, n ; } ; }' > "$rigLong"
rigLongOps="$( LC_ALL=C awk -v total="$rigLongCount" 'BEGIN { for ( n = 1 ; n <= total ; n++ ) { printf "%d ", n ; if ( n % 25 == 0 ) printf "v%d ", n ; } ; }' )"
rigRender feed "$rigTmp/k-long" "$rigLong"
rigAssert "300 operations in 24 runs of a subject are one post: 24 boxes, 48 blocks with their sections, within the 50" \
	"$( rigPostCount "$rigTmp/k-long" ):$( rigFlat "$rigTmp/k-long/000001.blocks" | LC_ALL=C grep -c -x -E 'blocks\.[0-9]+\.type=container' ):$( rigBlockCount "$rigTmp/k-long/000001.blocks" )" 1:24:48
rigAssert "the operations in its boxes are every one given, in order, once" "$( rigOpsOf "$rigTmp/k-long"/?????? )" "$rigLongOps"
rigAssert "and nothing else: one line per operation, besides the box titles" \
	"$( cat "$rigTmp/k-long"/?????? | LC_ALL=C grep -c -v -e '^BOX ' )" "$(( rigLongCount + rigLongCount / 25 ))"

echo "-- a section's text is at most 3000 characters: a long block has further sections, cut between lines --"
rigSect="$rigTmp/lines.sect"
LC_ALL=C awk 'BEGIN { for ( n = 1 ; n <= 200 ; n++ ) printf "2030-01-01T01:%02d:%02dZ TOOL Read path=/a/long/enough/path/file-number-%03d.md -> ok 10B/1L 1ms\n", int( n / 60 ), n % 60, n ; }' > "$rigSect"
rigRender feed "$rigTmp/k-sect" "$rigSect"
rigSectMax="$( rigTextMax "$rigTmp/k-sect/000001.blocks" section )"
rigAssert "200 lines of one member, about 7400 characters: one post, one box, three sections" \
	"$( rigPostCount "$rigTmp/k-sect" ):$( rigFlat "$rigTmp/k-sect/000001.blocks" | LC_ALL=C grep -c -x -E 'blocks\.[0-9]+\.type=container' ):$( rigFlat "$rigTmp/k-sect/000001.blocks" | LC_ALL=C sed -n 's/^blocks\.0\.child_blocks=\[//p' )" 1:1:3
rigAssert "no section over 3000 characters, and each filled to its last whole line" \
	"$( [ "$rigSectMax" -le 3000 ] && printf within || printf 'over: %s' "$rigSectMax" ):$( [ "$rigSectMax" -gt 2900 ] && printf filled || printf 'short: %s' "$rigSectMax" )" within:filled
rigAssert "never cut inside a line: every line of every section is whole, in order, once" \
	"$( LC_ALL=C grep -c -x -E '📖 Read `file-number-[0-9]{3}\.md` → 10 B' "$rigTmp/k-sect/000001" ):$( rigOpsOf "$rigTmp/k-sect/000001" )" "200:$( seq 1 200 | LC_ALL=C tr '\n' ' ' )"
rigAssert "the box's one date is its first line's" "$( sed -n 1p "$rigTmp/k-sect/000001" )" 'BOX [bust_in_silhouette] magic-tester | <!date^1893459601^{date_short_pretty} at {time}|2030-01-01 01:00 UTC>'
## Characters, not bytes: 30 lines of two-byte letters are about 2300 characters and 4100 bytes.
rigWide="$rigTmp/lines.wide"
rigWideLine="housekeeping: $( LC_ALL=C awk 'BEGIN { for ( n = 1 ; n <= 60 ; n++ ) printf "\321\217" ; }' )"
for rigN in $( seq 1 30 ) ; do printf '%s\n' "$rigWideLine" ; done > "$rigWide"
rigRender feed "$rigTmp/k-wide" "$rigWide"
rigAssert "counted in characters: over 3000 bytes and under 3000 characters is one section" \
	"$( rigFlat "$rigTmp/k-wide/000001.blocks" | LC_ALL=C sed -n 's/^blocks\.0\.child_blocks=\[//p' ):$( [ "$( LC_ALL=C wc -c < "$rigTmp/k-wide/000001.blocks" | tr -d ' ' )" -gt 3000 ] && printf over || printf under ):$( [ "$( rigTextMax "$rigTmp/k-wide/000001.blocks" section )" -le 3000 ] && printf within || printf over )" \
	"1:over:within"
for rigN in $( seq 1 10 ) ; do printf '%s\n' "$rigWideLine" ; done >> "$rigWide"
rigRender feed "$rigTmp/k-wide" "$rigWide"
rigAssert "control: 40 such lines, over 3000 characters, are two sections, each within" \
	"$( rigFlat "$rigTmp/k-wide/000001.blocks" | LC_ALL=C sed -n 's/^blocks\.0\.child_blocks=\[//p' ):$( [ "$( rigTextMax "$rigTmp/k-wide/000001.blocks" section )" -le 3000 ] && printf within || printf over )" "2:within"
for rigN in $( seq 1 40 ) ; do printf '%s\n' "$rigWideLine" ; done >> "$rigWide"
rigRender feed "$rigTmp/k-wide" "$rigWide"
rigAssert "as plain text, counted in characters too: over 8192 bytes and under 8192 characters is one post" \
	"$( ls "$rigTmp/k-wide" | LC_ALL=C grep -c '\.plain\.' ):$( [ "$( LC_ALL=C wc -c < "$rigTmp/k-wide/000001.plain.001" | tr -d ' ' )" -gt 8192 ] && printf over || printf under ):$( [ "$( rigChars "$rigTmp/k-wide/000001.plain.001" )" -le 8192 ] && printf within || printf over )" \
	"1:over:within"
for rigN in $( seq 1 80 ) ; do printf '%s\n' "$rigWideLine" ; done >> "$rigWide"
rigRender feed "$rigTmp/k-wide" "$rigWide"
rigAssert "control: 160 such lines, over 8192 characters, are two plain-text posts, each within" \
	"$( for rigCheckPost in "$rigTmp/k-wide"/000001.plain.* ; do [ "$( rigChars "$rigCheckPost" )" -le 8192 ] && printf within || printf over ; printf ' ' ; done )" "within within "

echo "-- a date token is never cut in two: it goes whole, or not at all --"
rigToken='<!date^1893456000^{date_num} {time}|2030-01-01 00:00 UTC>'
rigPad="$( LC_ALL=C awk 'BEGIN { for ( n = 1 ; n <= 2950 ; n++ ) printf "x" ; }' )"
rigRender notice "$rigTmp/k-cut" /dev/null what="$rigPad $rigToken and a tail"
rigAssert "a line over 3000 characters is cut, with its ellipsis, before a token the cut would fall inside" \
	"$( [ "$( rigTextMax "$rigTmp/k-cut/000001.blocks" section )" -le 3000 ] && printf within || printf over ):$( sed -n 2p "$rigTmp/k-cut/000001" | LC_ALL=C grep -c -e '<!date' -e '!date' -e 'UTC' ):$( sed -n 2p "$rigTmp/k-cut/000001" | LC_ALL=C grep -c 'x …$' )" within:0:1
rigRender notice "$rigTmp/k-cut" /dev/null what="${rigPad:0:2900} $rigToken and a tail ${rigPad:0:100}"
rigAssert "control: a token that ends before the cut stays whole, and the cut comes after it" \
	"$( [ "$( rigTextMax "$rigTmp/k-cut/000001.blocks" section )" -le 3000 ] && printf within || printf over ):$( sed -n 2p "$rigTmp/k-cut/000001" | LC_ALL=C grep -c -F "$rigToken and a tail x" ):$( sed -n 2p "$rigTmp/k-cut/000001" | LC_ALL=C grep -c '…$' )" within:1:1

echo "-- a box has at most 10 children: a longer block goes on in a further box with the same title --"
rigKids="$rigTmp/lines.kids"
LC_ALL=C awk 'BEGIN { for ( n = 1 ; n <= 1000 ; n++ ) printf "2030-01-01T%02d:%02d:%02dZ TOOL Read path=/a/long/enough/path/file-number-%04d.md -> ok 10B/1L 1ms\n", 2 + int( n / 3600 ), int( n / 60 ) % 60, n % 60, n ; }' > "$rigKids"
rigRender feed "$rigTmp/k-kids" "$rigKids"
rigAssert "1000 lines of one member, 13 sections: one post, two boxes, 10 children in the first and the rest in the second" \
	"$( rigPostCount "$rigTmp/k-kids" ):$( rigFlat "$rigTmp/k-kids/000001.blocks" | LC_ALL=C sed -n 's/^blocks\.[0-9]*\.child_blocks=\[//p' | LC_ALL=C tr '\n' ' ' ):$( rigBlockCount "$rigTmp/k-kids/000001.blocks" )" "1:10 3 :15"
rigAssert "the further box has the same title" "$( rigTitle "$rigTmp/k-kids/000001.blocks" 1 )" "$( rigTitle "$rigTmp/k-kids/000001.blocks" 0 )"
rigAssert "and its subtitle is one date, the time of its own first line" \
	"$( LC_ALL=C awk '/^BOX / { boxes++ ; if ( boxes == 2 ) { at = $0 ; sub( /.*<!date\^/, "", at ) ; sub( /\^.*/, "", at ) ; want = 1 ; } next ; } want { n = $0 ; sub( /.*file-number-0*/, "", n ) ; sub( /\.md.*/, "", n ) ; print ( at == 1893463200 + n ? "its own first line" : "not: " at " for line " n ) ; want = 0 ; }' "$rigTmp/k-kids/000001" )" 'its own first line'
rigAssert "no section over 3000 characters, every line whole, in order, once" \
	"$( [ "$( rigTextMax "$rigTmp/k-kids/000001.blocks" section )" -le 3000 ] && printf within || printf over ):$( rigOpsOf "$rigTmp/k-kids/000001" | cksum )" "within:$( seq 1 1000 | LC_ALL=C tr '\n' ' ' | cksum )"

echo "-- a post has at most 50 blocks, a box's children counted too: what is beyond goes in the next post --"
rigManyCount=60
rigMany="$rigTmp/lines.many"
LC_ALL=C awk -v total="$rigManyCount" 'BEGIN { for ( n = 1 ; n <= total ; n++ ) { printf "2030-01-01T03:%02d:%02dZ TOOL Read path=/a/long/enough/path/file-number-%03d.md -> ok 10B/1L 1ms\n", int( n / 60 ), n % 60, n ; printf "2030-01-01T03:%02d:%02dZ VERDICT item=rig-item-%03d by=magic-tester text=\"accepted\"\n", int( n / 60 ), n % 60, n ; } ; }' > "$rigMany"
rigManyOps="$( LC_ALL=C awk -v total="$rigManyCount" 'BEGIN { for ( n = 1 ; n <= total ; n++ ) printf "%d v%d ", n, n ; }' )"
rigRender feed "$rigTmp/k-many" "$rigMany"
rigAssert "120 runs of a subject, 240 blocks: five posts, none over 50 blocks, each full but the last" \
	"$( rigPostCount "$rigTmp/k-many" ):$( for rigCheckPost in "$rigTmp/k-many"/*.blocks ; do printf '%s ' "$( rigBlockCount "$rigCheckPost" )" ; done )" "5:50 50 50 50 40 "
rigAssert "children are counted: 25 boxes and their 25 sections fill a post" \
	"$( rigFlat "$rigTmp/k-many/000001.blocks" | LC_ALL=C grep -c -x -E 'blocks\.[0-9]+\.type=container' ):$( rigFlat "$rigTmp/k-many/000001.blocks" | LC_ALL=C grep -c -E '^blocks\.[0-9]+\.child_blocks\.[0-9]+\.type=' )" 25:25
rigAssert "a post is cut between boxes: each opens with a box, and none is anything but boxes" \
	"$( for rigCheckPost in "$rigTmp/k-many"/?????? ; do head -1 "$rigCheckPost" | LC_ALL=C cut -c1-3 | LC_ALL=C tr '\n' ' ' ; rigShape "$rigCheckPost.blocks" | LC_ALL=C tr '\n' ' ' ; done )" 'BOX 0:0:0:0:0 BOX 0:0:0:0:0 BOX 0:0:0:0:0 BOX 0:0:0:0:0 BOX 0:0:0:0:0 '
rigAssert "the operations over the posts are every one given, in order, once" "$( rigOpsOf "$rigTmp/k-many"/?????? )" "$rigManyOps"
rigAssert "each post carries its own short text, none empty" \
	"$( cat "$rigTmp/k-many/000001.text" ):$( cat "$rigTmp/k-many/000005.text" ):$( for rigCheckPost in "$rigTmp/k-many"/*.text ; do [ -s "$rigCheckPost" ] || printf 'empty ' ; done )" \
	'magic-tester, magic-tester (run abcdef01) · 25 lines:magic-tester, magic-tester (run abcdef01) · 20 lines:'

echo "-- the same post as plain text, for a Slack that refuses its blocks: posts of at most 8192 characters --"
rigCheckOver=0 ; rigCheckHead=0 ; rigCheckFence=0
for rigCheckPost in "$rigTmp/k-long"/000001.plain.* ; do
	[ "$( rigChars "$rigCheckPost" )" -le 8192 ] || rigCheckOver=$(( rigCheckOver + 1 ))
	[ -n "$( head -1 "$rigCheckPost" | rigPlainHeaders )" ] || rigCheckHead=$(( rigCheckHead + 1 ))
	[ "$( LC_ALL=C grep -c -F '```' "$rigCheckPost" )" = 0 ] || rigCheckFence=$(( rigCheckFence + 1 ))
done
rigAssert "the long post is several plain-text posts" "$( [ "$( ls "$rigTmp/k-long" | LC_ALL=C grep -c '\.plain\.' )" -gt 2 ] && printf yes || printf no )" yes
rigAssert "none over 8192 characters, each opening with its block's header, none with a code fence" "$rigCheckOver:$rigCheckHead:$rigCheckFence" 0:0:0
rigAssert "the operations, joined again, are every one given, in order, once" "$( rigOpsOf "$rigTmp/k-long"/000001.plain.* )" "$rigLongOps"
rigAssert "and nothing else: one line per operation, besides the headers and the empty line before each" \
	"$( LC_ALL=C awk 1 "$rigTmp/k-long"/000001.plain.* | LC_ALL=C grep -c -v -e '^👤 ' -e '^🧵 session ' -e '^⚙️ system' -e '^$' )" "$(( rigLongCount + rigLongCount / 25 ))"
rigCheckBad=0
for rigCheckPost in "$rigTmp/k-long"/000001.plain.* ; do [ "$( rigBlankCheck "$rigCheckPost" | LC_ALL=C cut -d: -f2 )" = 0 ] || rigCheckBad=$(( rigCheckBad + 1 )) ; done
rigAssert "cut into posts, each still opens with its header, an empty line only before its later ones" "$rigCheckBad" 0
rigAssert "each post's plain text holds that post's own lines, no other's: the same operations as its boxes" \
	"$( for rigCheckPost in "$rigTmp/k-many"/?????? ; do [ "$( rigOpsOf "$rigCheckPost".plain.* )" = "$( rigOpsOf "$rigCheckPost" )" ] && printf same || printf differs ; printf ' ' ; done )" 'same same same same same '
echo "-- the knobs are gone: the chunk size and the poll interval are fixed in code --"
head -40 "$rigWide" > "$rigTmp/lines.wide40"
MDAT_EVENT_TRACK_CHUNK_BYTES=300 rigRender feed "$rigTmp/k-wide" "$rigTmp/lines.wide40"
rigAssert "MDAT_EVENT_TRACK_CHUNK_BYTES changes nothing: still one post, and one plain-text post beside it" \
	"$( rigPostCount "$rigTmp/k-wide" ):$( ls "$rigTmp/k-wide" | LC_ALL=C grep -c '\.plain\.' )" 1:1
rigAssert "neither knob is read anywhere in sh-lib" \
	"$( LC_ALL=C grep -r -l -e 'MDAT_EVENT_TRACK_CHUNK_BYTES' -e 'MDAT_EVENT_TRACK_POLL_SECONDS' -e 'ETP_CAP' "$rigLib" | LC_ALL=C awk 'END { print NR ; }' )" 0
rigAssert "the feed polls every 4 s: with the 7 s window, under 12 s from a line to its send" \
	"$( LC_ALL=C grep -c -e '^	local .*runFeed .* runPoll=4 ' "$rigLib/event-track/AgentsTools.EventTrackFeed.include" )" 1
rigAssert "the window is 7 s, in the loop and in the nap, and no 5 s window is left" \
	"$( LC_ALL=C grep -c -e 'runNow - runSince )) -ge 7 ]' -e 'runSince + 7 - runNow' "$rigLib/event-track/AgentsTools.EventTrackFeed.include" ):$( LC_ALL=C grep -c -e 'runSince + 5' -e 'runSince )) -ge 5' "$rigLib/event-track/AgentsTools.EventTrackFeed.include" )" 2:0

## ---------------------------------------------------------------------------
echo "-- no line ends a post early, and the feed sends its posts in order --"
## ---------------------------------------------------------------------------
. "$rigLib/event-track/AgentsTools.EventTrackFeed.include"
rigPlan(){ ## all (1|0), lines... -- the planner's posts and open post, marks as #POST and #OPEN, lines as their third word
	local planAll="$1"
	shift
	printf '2030-01-01T00:00:00Z %s\n' "$@" | ETF_ALL="$planAll" LC_ALL=C awk -f "$rigLib/event-track/AgentsEventTrackFeedPlan.awk" \
		| LC_ALL=C tr '\001' '#' | LC_ALL=C awk '/^#/ { printf "%s ", $0 ; next ; } { printf "%s ", $2 ; }'
}
rigAssert "ordinary lines stay in the open post" "$( rigPlan 0 'TOOL Read path=/x -> ok' 'ROUND n=1' 'VERDICT item=x' )" '#OPEN TOOL ROUND VERDICT '
rigAssert "an error or a refusal does not end the post: every line stays open, in order" \
	"$( rigPlan 0 'TOOL Read path=/x -> ok' 'TOOL Edit path=/x -> refused "x"' 'TOOL Glob pattern=* -> ok' )" '#OPEN TOOL TOOL TOOL '
rigAssert "fixed in code: no kind of line ends a post, errors, refusals and session events included" \
	"$( for rigKind in 'ERROR source=cli' 'TOOL Read -> error "x"' 'TOOL Edit -> refused "x"' 'RESULT outcome=error' 'START session=x' 'END outcome=failed' 'MODEL model=m' 'RESTART n=1' 'HANDBACK to=x' 'DISMISSED' 'ENDING item=x' \
		'TOOL Read -> ok' 'ROUND n=1' 'FINAL' 'RESULT outcome=ok' 'REVIEW item=x' 'VERDICT item=x' 'NOTE by=x' 'MSG-OUT to=x' 'WAIT-RESULT' ; do
		rigGot="$( rigPlan 0 "$rigKind" )" ; [ "${rigGot#\#POST}" != "$rigGot" ] && printf 'now ' || printf 'open ' ; done )" \
	'open open open open open open open open open open open open open open open open open open open open '
MDAT_EVENT_TRACK_BATCH_SECONDS=1 MDAT_EVENT_TRACK_IMMEDIATE_KINDS=ROUND
rigAssert "the knobs are gone: MDAT_EVENT_TRACK_IMMEDIATE_KINDS changes nothing" "$( rigPlan 0 'ROUND n=1' )" '#OPEN ROUND '
unset MDAT_EVENT_TRACK_BATCH_SECONDS MDAT_EVENT_TRACK_IMMEDIATE_KINDS
rigAssert "a call is one unit: a handback's TOOL line goes with it" \
	"$( rigPlan 1 'TOOL Read -> ok' 'TOOL SubagentHandback to=x -> ok' 'HANDBACK to=x' )" '#POST TOOL TOOL HANDBACK #OPEN '
rigAssert "a failed ask keeps its ASK and ANSWER in the one post" \
	"$( rigPlan 1 'TOOL AskUserQuestion to=x -> error "e"' 'ASK to=x' 'ANSWER' 'TOOL Read -> ok' )" '#POST TOOL ASK ANSWER TOOL #OPEN '
rigAssert "with all, the open post goes, whole" "$( rigPlan 1 'TOOL Read -> ok' 'ROUND n=1' )" '#POST TOOL ROUND #OPEN '
## Every send recorded, begun and ended, its lines kept: the order and one at a time show.
rigSends="$rigTmp/sends"
: > "$rigSends"
AgentsEventTrackFeedSend(){ { printf 'BEGIN %s %s %s\n' "$1" "$2" "$3" ; cat ; } >> "$rigSends" ; sleep 1 ; printf 'END\n' >> "$rigSends" ; }
rigFeedIn="$( printf '2030-01-01T00:06:%02dZ %s\n' 1 'TOOL Read path=/x/1 -> ok' 2 'NOTE by=x' 3 'TOOL Edit path=/x/3 -> error "e"' 4 'TOOL Read path=/x/4 -> ok' \
	5 'HANDBACK to=x' 6 'TOOL Read path=/x/6 -> ok' 7 'ROUND n=7' )"
rigOpen="$( AgentsEventTrackFeedPost magic-tester "CRIG:9.9" "$rigFeedIn" rig-sid 0 )"
rigAssert "no post goes while the window runs: nothing sent, every line stays open" \
	"$( LC_ALL=C grep -c '^BEGIN ' "$rigSends" ):$( printf '%s\n' "$rigOpen" | LC_ALL=C awk 'END { print NR ; }' )" '0:7'
rigAssert "strict order: what stays open is every line given, in order, once" \
	"$( printf '%s\n' "$rigOpen" | cksum )" "$( printf '%s\n' "$rigFeedIn" | cksum )"
rigAssert "at the window's end the post goes once, whole, in order" \
	"$( AgentsEventTrackFeedPost magic-tester "CRIG:9.9" "$rigFeedIn" rig-sid 1 > /dev/null ; LC_ALL=C grep -c '^BEGIN magic-tester CRIG:9.9 rig-sid$' "$rigSends" ):$( LC_ALL=C grep -v -e '^BEGIN ' -e '^END$' "$rigSends" | cksum )" "1:$( printf '%s\n' "$rigFeedIn" | cksum )"
## A process this check keeps is signalled through the rig's one helper (sh-test/check-fixtures/rig-processes.include.sh), by when it began.
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || rigRefuse "the rig's process helper is missing from the package: sh-test/check-fixtures/rig-processes.include.sh"
## The real poster loop: a line, another 5 s later (a poll after the first), then quiet. Both go in one post, 7 s after the first line is read.
## The poster runs only for a caller that asks for it (MDAT_SPAWN_PROXY_OWN_FEED): otherwise the comms service thread posts the feed.
rigRunWs="$rigTmp/feed-run" ; rigRunFeed="$rigRunWs/.local/agents/sessions/rig-run/feed"
mkdir -p "${rigRunFeed%/feed}" ; : > "$rigSends"
( MMDAPP="$rigRunWs" ; MDAT_SPAWN_PROXY_OWN_FEED=yes ; AgentsEventTrackFeedSend(){ { printf 'BEGIN %s\n' "$( date +%s )" ; cat ; } >> "$rigSends" ; } ; AgentsEventTrackFeedRun rig-run magic-tester "CRIG:9.8" ) &
rigRunPid=$! ; rigProcNote "$rigRunPid"
rigRunAt="$( date +%s )"
printf '%s\n' '2030-01-01T00:07:01Z TOOL Read path=/run/1 -> ok' >> "$rigRunFeed"
sleep 5
printf '%s\n' '2030-01-01T00:07:06Z TOOL Read path=/run/2 -> ok' >> "$rigRunFeed"
sleep 12
rigRunSends="$( LC_ALL=C grep -c '^BEGIN ' "$rigSends" )"
rigProcSignal TERM "$rigRunPid" || : ; wait "$rigRunPid" 2> /dev/null || :
rigRunSentAt="$( LC_ALL=C sed -n 's/^BEGIN //p' "$rigSends" | sed -n 1p )"
rigAssert "the poster holds its first line through the window: one post, both lines, in order" \
	"$rigRunSends:$( LC_ALL=C grep -o '/run/[12]' "$rigSends" | LC_ALL=C tr '\n' ' ' )" "1:/run/1 /run/2 "
rigAssert "and that post goes no sooner than 7 s after the first line" "$( [ -n "$rigRunSentAt" ] && [ $(( rigRunSentAt - rigRunAt )) -ge 7 ] && printf yes || printf no )" yes
## A TERM that lands while a window is being posted ends the poster after that post, never with a second post of the same window.
rigTermWs="$rigTmp/feed-term" ; mkdir -p "$rigTermWs/.local/agents/sessions/rig-term" "$rigTermWs/.local/temp" ; : > "$rigTmp/term.posts"
( MMDAPP="$rigTermWs" ; MDAT_SPAWN_PROXY_OWN_FEED=yes
  AgentsEventTrackFeedPost(){
	if [ "$5" = 1 ] && [ -n "$3" ] ; then printf '%s\n' "$3" >> "$rigTmp/term.posts" ; : > "$rigTmp/term.inpost" ; command sleep 3 ; rm -f "$rigTmp/term.inpost" ; return 0 ; fi
	[ "$5" = 1 ] || printf '%s' "$3"
  }
  AgentsEventTrackFeedRun rig-term magic-tester "CRIG:9.7" ) &
rigTermPid=$! ; rigProcNote "$rigTermPid"
printf '%s\n' '2030-01-01T00:07:01Z TOOL Read path=/term/1 -> ok' >> "$rigTermWs/.local/agents/sessions/rig-term/feed"
rigTermWait=0
while [ ! -f "$rigTmp/term.inpost" ] && [ "$rigTermWait" -lt 200 ] ; do sleep 0.1 ; rigTermWait=$(( rigTermWait + 1 )) ; done
rigProcSignal TERM "$rigTermPid" || : ; wait "$rigTermPid" 2> /dev/null || :
rigAssert "a TERM during a window's post ends the poster after it: the window is posted once" \
	"$( [ "$rigTermWait" -lt 200 ] && printf posting || printf never ):$( LC_ALL=C grep -c -F '/term/1' "$rigTmp/term.posts" )" "posting:1"
## The real send, its op a fake: what the feed hands the post op.
. "$rigLib/event-track/AgentsTools.EventTrackFeed.include"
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

## ---------------------------------------------------------------------------
echo "-- the op posts through the shared Slack call, offline --"
## ---------------------------------------------------------------------------
mkdir -p "$rigTmp/bin" "$rigTmp/ws/.local/.agents" "$rigTmp/data" "$rigTmp/home" "$rigTmp/scenario"
printf 'SLACK_CHANNEL_MAGIC_TEAM=CRIG00001\nSLACK_CHANNEL_EVENT_TRACK=CRIGTRACK\nSLACK_BOT_TOKEN=rig-not-a-token\n' > "$rigTmp/ws/.local/.agents/magic-team.agent.env"
## A Slack-shaped curl: logs each method, and for each post whether it carried blocks or text
## alone (kinds), keeps each body, answers by method; a scenario file makes the next call
## (ratelimit-once) or a numbered call (ratelimit-call) rate-limited, with status and
## Retry-After where -D names a file, or every post refused (refuse), or only a post with
## blocks refused, by an error that names them (refuse-blocks) or one that points into them
## (refuse-blocks-pointer), or only a post of text alone refused (refuse-text).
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
rigCallNo="$( awk 'END { print NR ; }' "$RIG_SCENARIO/calls" )"
if [ -f "$RIG_SCENARIO/ratelimit-once" ] || { [ -f "$RIG_SCENARIO/ratelimit-call" ] && [ "$( cat "$RIG_SCENARIO/ratelimit-call" )" = "$rigCallNo" ] ; } ; then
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
		rigN=$(( $( cat "$RIG_SCENARIO/posts" 2>/dev/null || echo 0 ) + 1 ))
		printf '%s' "$rigN" > "$RIG_SCENARIO/posts"
		[ -z "$rigBody" ] || cp "$rigBody" "$RIG_SCENARIO/post.$rigN"
		printf '{"ok":true,"channel":"CRIGTRACK","ts":"1700000001.%06d","message":{"ts":"1700000001.%06d"}}\n' "$(( 100 + rigN ))" "$(( 100 + rigN ))"
	;;
	*) printf '{"ok":false,"error":"rig_unhandled"}\n' ;;
esac
RIGEOF
chmod +x "$rigTmp/bin/curl"
## The op's own pace wait is a short one here, so this check spends no 7 s on every post it
## makes: the pacing itself is asserted exactly, with a clock of its own, in the collector
## section below. A short wait, not none, so the outbox's locks still yield to one another.
## The feed's own runs keep the real sleep, which their windows need.
mkdir -p "$rigTmp/opsleep"
printf '%s\n' '#!/usr/bin/env bash' '/bin/sleep 0.05' > "$rigTmp/opsleep/sleep"
chmod +x "$rigTmp/opsleep/sleep"
rigOpPath="$rigTmp/bin:$rigTmp/opsleep:/usr/bin:/bin:/usr/sbin:/sbin"
## The op runs as a job of its own process group: what it starts in a job apart and does not wait for (a refusal's post, a
## grant's, a drain of a thread's outbox) is still the op's, so its group is waited for, 60 s at most, before the push.
rigOp(){ ## stdin file, op arguments... -- stdout to op.out, stderr to op.err, rc to rigOpRc
	local opIn="$1" opGroup="" opWait=0 ; shift
	set -m
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigOpPath" \
		MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_SESSION_ID=rig-sender-session RIG_SCENARIO="$rigTmp/scenario" RIG_TMP="$rigTmp" RIG_FN="$rigFn" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
			case "$( command -v curl )" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: curl is not the rig fake" >&2 ; exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" "$@"
		' rig "$@" < "$opIn" > "$rigTmp/op.out" 2> "$rigTmp/op.err" &
	opGroup=$!
	set +m
	rigOpRc=0
	wait "$opGroup" || rigOpRc=$?
	while [ "$opWait" -lt 600 ] && pgrep -g "$opGroup" > /dev/null 2>&1 ; do sleep 0.1 ; opWait=$(( opWait + 1 )) ; done
	[ -n "${rigNoPush:-}" ] || rigPush
}
## One push of every comms outbox of the rig, as the comms reader makes it (AgentsToolsCommsCachePushAll): a post into a thread
## waits there for the reader, which the runner of the checks keeps off, so the rig pushes after each op and each spawn. A post
## into a thread reaches that outbox through a drain started apart (AgentsTools.EventTrackSend.include), so the push first waits,
## 60 s at most, until no thread's outbox holds a record, so that each op's posts are sent before the next op runs.
rigPush(){
	local pushWait=0
	while [ "$pushWait" -lt 600 ] && compgen -G "$rigTmp/ws/.local/agents/event-track-send/*.*/[0-9]*" > /dev/null ; do
		sleep 0.1 ; pushWait=$(( pushWait + 1 ))
	done
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigOpPath" \
		MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" RIG_SCENARIO="$rigTmp/scenario" RIG_TMP="$rigTmp" \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
			case "$( command -v curl )" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: curl is not the rig fake" >&2 ; exit 99 ;; esac
			cd "$MMDAPP" || exit 99
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/session/AgentsTools.SessionComms.include" || exit 99
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/comms/AgentsTools.CommsCache.include" || exit 99
			## Pass after pass, a second apart and 60 at most, until no outbox holds a post: a post the writer holds back goes in a later pass.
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
rigCalls(){ LC_ALL=C grep -c -x -F "$1" "$rigTmp/scenario/calls" 2>/dev/null || : ; }
rigLog(){ cat "$rigTmp/ws/.local/agents"/comms-slack-send.*.log 2>/dev/null ; }
rigLines="$rigTmp/lines"
printf '%s\n' '2030-01-01T00:01:00Z TOOL Read path=/x/the-file.md -> ok 3B/1L 2ms' '2030-01-01T00:01:02Z ROUND n=4 in=1 cache-read=2 cache-write=0 out=3' > "$rigLines"

rigReset
rigOp "$rigLines" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin
rigAssert "a feed post succeeds"                         "$rigOpRc" 0
rigAssert "one chat.postMessage, no edit, and no addressee lookup" "$( rigCalls chat.postMessage ):$( rigCalls chat.update ):$( rigCalls conversations.info ):$( rigCalls auth.test )" 1:0:0:0
rigBody="$rigTmp/scenario/post.1"
rigAssert "to the event-track channel, top level"        "$( rigYes env LC_ALL=C grep -q -F '"channel":"CRIGTRACK","text":"' "$rigBody" ):$( rigYes env LC_ALL=C grep -q -F 'thread_ts' "$rigBody" )" yes:no
rigFlat "$rigBody" > "$rigTmp/flat.body"
rigAssert "what was sent is JSON: the channel, a short text that is not empty, the blocks, the metadata" \
	"$( LC_ALL=C grep -c -x -F -e 'channel=CRIGTRACK' -e 'text=magic-tester · 2 lines' -e 'blocks=[1' -e 'metadata.event_type=magic_sender' "$rigTmp/flat.body" ):$( LC_ALL=C grep -c 'NOT-JSON' "$rigTmp/flat.body" )" 4:0
rigAssert "its blocks are the box: the member's title, one date under it, then one line per operation in a section" \
	"$( rigBoxes "$rigBody" | LC_ALL=C tr '\n' '|' )" \
	'BOX [bust_in_silhouette] magic-tester | <!date^1893456060^{date_short_pretty} at {time}|2030-01-01 00:01 UTC>|📖 Read `the-file.md` → 3 B|🧠 round 4 · in 1 · cache 2 · out 3|'
rigAssert "the box sent is the approved structure, leaf by leaf" \
	"$( LC_ALL=C grep -e '^blocks\.' "$rigTmp/flat.body" | LC_ALL=C grep -v -E '=[{[][0-9]+$' | LC_ALL=C tr '\n' '|' )" \
	'blocks.0.type=container|blocks.0.width=full|blocks.0.rich_text_title.type=rich_text|blocks.0.rich_text_title.elements.0.type=rich_text_section|blocks.0.rich_text_title.elements.0.elements.0.type=emoji|blocks.0.rich_text_title.elements.0.elements.0.name=bust_in_silhouette|blocks.0.rich_text_title.elements.0.elements.1.type=text|blocks.0.rich_text_title.elements.0.elements.1.text= magic-tester|blocks.0.subtitle.type=mrkdwn|blocks.0.subtitle.text=<!date^1893456060^{date_short_pretty} at {time}|2030-01-01 00:01 UTC>|blocks.0.child_blocks.0.type=section|blocks.0.child_blocks.0.text.type=mrkdwn|blocks.0.child_blocks.0.text.text=📖 Read `the-file.md` → 3 B\n🧠 round 4 · in 1 · cache 2 · out 3|'
rigAssert "nothing but the box: no block outside one, no odd child, no divider, no quote bar, no empty line" "$( rigShape "$rigBody" )" 0:0:0:0:0
rigAssert "one post, and it carried blocks" "$( LC_ALL=C tr '\n' ' ' < "$rigTmp/scenario/kinds" )" 'blocks '
rigAssert "no code fence, no raw line, no @here and no addressee line" \
	"$( LC_ALL=C grep -c -e '```' -e 'TOOL Read' -e '@here' -e '\\n→' "$rigBody" )" 0
rigAssert "the sender is named in its metadata, with the kind and the session the post belongs to" "$( rigYes env LC_ALL=C grep -q -F '"metadata":{"event_type":"magic_sender","event_payload":{"sender":"magic-tester","tracking":"feed","session":"abcdef01-2345"}}' "$rigBody" )" yes
rigAssert "the post is reported as the member send reports one" "$( LC_ALL=C grep -c -e '^SENT_MESSAGE_CHANNEL=CRIGTRACK$' -e '^SENT_MESSAGE_TS=1700000001.000101$' "$rigTmp/op.err" )" 2
rigAssert "one ok line in the monthly send log, as the bot" "$( rigLog | LC_ALL=C awk -F'\t' '$2 == "magic-tester" && $3 == "event-track" && $4 == "CRIGTRACK" && $5 == "bot" && $6 == "ok" && $8 == "rig-sender-session" { n++ ; } END { print n + 0 ; }' )" 1

echo "-- a long post to a conversation threads its later parts under the first, in order --"
rigReset
rigOp "$rigMany" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin
rigPosts="$( cat "$rigTmp/scenario/posts" 2>/dev/null || echo 0 )"
rigAssert "several posts, each with its blocks, no edit" "$rigOpRc:$rigPosts:$( LC_ALL=C tr '\n' ' ' < "$rigTmp/scenario/kinds" ):$( rigCalls chat.update )" '0:5:blocks blocks blocks blocks blocks :0'
rigAssert "none over Slack's 50 blocks, a box's children counted too" \
	"$( for rigN in $( seq 1 "$rigPosts" ) ; do printf '%s ' "$( rigBlockCount "$rigTmp/scenario/post.$rigN" )" ; done )" '50 50 50 50 40 '
rigAssert "the first opens the thread, every later one is in it" \
	"$( rigYes env LC_ALL=C grep -q -F 'thread_ts' "$rigTmp/scenario/post.1" ):$( LC_ALL=C grep -l -F '"thread_ts":"1700000001.000101"' "$rigTmp/scenario"/post.[0-9]* | LC_ALL=C awk 'END { print NR ; }' )" "no:$(( rigPosts - 1 ))"
rigOrder(){ for rigN in $( seq 1 "$1" ) ; do LC_ALL=C grep -o 'file-number-[0-9]*' "$rigTmp/scenario/post.$rigN" ; done | LC_ALL=C sed 's/^file-number-0*//' | LC_ALL=C tr '\n' ' ' ; }
rigAssert "every operation posted once, in order"        "$( rigOrder "$rigPosts" )" "$( seq 1 "$rigManyCount" | LC_ALL=C tr '\n' ' ' )"
rigAssert "only the first post is reported as the one sent, the thread's root" \
	"$( LC_ALL=C grep -c -e '^SENT_MESSAGE_TS=' "$rigTmp/op.err" ):$( LC_ALL=C grep -c -x -e 'SENT_MESSAGE_TS=1700000001.000101' "$rigTmp/op.err" ):$( LC_ALL=C grep -c -e '^EVENT_TRACK_POST=CRIGTRACK:' "$rigTmp/op.out" )" 1:1:5

echo "-- a rate limit is waited out by the shared call, and the order holds --"
rigReset
: > "$rigTmp/scenario/ratelimit-once"
rigOp "$rigLines" --intern-op-event-track-post magic-tester event-track --kind feed --from-stdin
rigAssert "two calls, one post"                          "$rigOpRc:$( rigCalls chat.postMessage ):$( cat "$rigTmp/scenario/posts" )" 0:2:1
rigAssert "the wait was said"                            "$( LC_ALL=C grep -c 'waiting 1s as Retry-After asks' "$rigTmp/op.err" )" 1
rigReset
printf '3' > "$rigTmp/scenario/ratelimit-call"
rigOp "$rigMany" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin
rigPosts="$( cat "$rigTmp/scenario/posts" 2>/dev/null || echo 0 )"
rigAssert "a part held back by Retry-After is posted once it may, the parts still in order" \
	"$rigOpRc:$( LC_ALL=C grep -c 'waiting 1s as Retry-After asks' "$rigTmp/op.err" ):$( rigOrder "$rigPosts" )" "0:1:$( seq 1 "$rigManyCount" | LC_ALL=C tr '\n' ' ' )"

echo "-- into a thread; and no post is ever edited: the op has no edit option --"
rigReset
rigOp /dev/null --intern-op-event-track-post magic-tester CRIGTRACK:1699999999.000001 --kind end --session-id abcdef01-2345 --field outcome=succeeded
rigAssert "a post into a thread names it"                "$rigOpRc:$( rigYes env LC_ALL=C grep -q -F '"thread_ts":"1699999999.000001"' "$rigTmp/scenario/post.1" )" 0:yes
rigReset
rigOp /dev/null --intern-op-event-track-post magic-tester CRIGTRACK:1699999999.000001 --kind start --session-id abcdef01-2345 --field cli=rig-cli --update
rigAssert "--update is refused as an unknown option, and no Slack call is made" \
	"$rigOpRc:$( LC_ALL=C grep -c -F 'invalid option: --update' "$rigTmp/op.err" ):$( [ -s "$rigTmp/scenario/calls" ] && printf called || printf none )" 1:1:none
rigAssert "no tracking-post path in sh-lib calls chat.update or passes --update" \
	"$( LC_ALL=C grep -l -e 'chat\.update' -e 'event-track-post.*--update' "$rigLib"/event-track/AgentsTools.InternOpEventTrackPost.include "$rigLib"/spawn/AgentsTools.InternOpAgentSpawnProxy.include "$rigLib"/event-track/AgentsTools.EventTrackFeed.include | LC_ALL=C awk 'END { print NR ; }' )" 0

echo "-- a refused post fails, said and logged --"
rigReset
: > "$rigTmp/scenario/refuse"
rigLogBefore="$( rigLog | LC_ALL=C awk 'END { print NR ; }' )"
rigOp "$rigLines" --intern-op-event-track-post magic-tester event-track --kind feed --from-stdin
rigAssert "the op fails with one ERROR line"             "$rigOpRc:$( LC_ALL=C grep -c '^⛔ ERROR: .*--intern-op-event-track-post: the feed post, part 1 of 1, was not posted' "$rigTmp/op.err" )" 1:1
rigAssert "and logs it failed"                           "$( rigLog | LC_ALL=C awk -F'\t' -v from="$rigLogBefore" 'NR > from && $6 == "failed" { n++ ; } END { print n + 0 ; }' )" 1
rigAssert "a refusal that is not about the blocks is not sent again as text" \
	"$( LC_ALL=C tr '\n' ' ' < "$rigTmp/scenario/kinds" ):$( LC_ALL=C grep -c 'Slack refused the blocks' "$rigTmp/op.err" )" 'blocks :0'

## ---------------------------------------------------------------------------
echo "-- a post whose blocks Slack refuses goes once more as plain text, with a warning: nothing is lost --"
## ---------------------------------------------------------------------------
rigReset
: > "$rigTmp/scenario/refuse-blocks"
rigLogBefore="$( rigLog | LC_ALL=C awk 'END { print NR ; }' )"
rigOp "$rigLines" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin
rigAssert "the op succeeds: the blocks once, refused, then the same post once as text" \
	"$rigOpRc:$( LC_ALL=C tr '\n' ' ' < "$rigTmp/scenario/kinds" ):$( cat "$rigTmp/scenario/posts" 2>/dev/null )" '0:blocks text :1'
rigFlat "$rigTmp/scenario/post.1" > "$rigTmp/flat.body"
rigAssert "the text sent is the plain-text rendering: the member's header with its span, then one line per operation, and no blocks" \
	"$( LC_ALL=C grep -c -x -F 'text=👤 *magic-tester* · <!date^1893456060^{time_secs}|00:01:00 UTC>–<!date^1893456062^{time_secs}|00:01:02 UTC>\n📖 Read `the-file.md` → 3 B\n🧠 round 4 · in 1 · cache 2 · out 3' "$rigTmp/flat.body" ):$( LC_ALL=C grep -c -e '^blocks' "$rigTmp/flat.body" ):$( LC_ALL=C grep -c -x -F 'channel=CRIGTRACK' "$rigTmp/flat.body" )" 1:0:1
rigAssert "a warning says so, naming the post and Slack's error" \
	"$( LC_ALL=C grep -c '^⚠️ WARNING: .*--intern-op-event-track-post: Slack refused the blocks of the feed post, part 1 of 1 (invalid_blocks), so it goes as plain text instead' "$rigTmp/op.err" ):$( LC_ALL=C grep -c '⛔ ERROR: .*--intern-op-event-track-post' "$rigTmp/op.err" )" 1:0
rigAssert "the post is reported and logged as sent, as text" \
	"$( LC_ALL=C grep -c -x -e 'SENT_MESSAGE_TS=1700000001.000101' "$rigTmp/op.err" ):$( rigLog | LC_ALL=C awk -F'\t' -v from="$rigLogBefore" 'NR > from && $6 == "ok" && index( $7, "posted as text" ) > 0 { n++ ; } NR > from && $6 == "failed" { bad++ ; } END { print n + 0 ":" bad + 0 ; }' )" 1:1:0
rigAssert "the log row says which part of how many it was, and how many lines the window held" \
	"$( rigLog | LC_ALL=C awk -F'\t' -v from="$rigLogBefore" 'NR > from && $6 == "ok" && index( $7, " part 1 of 1 lines=2 ts=" ) > 0 { n++ ; } END { print n + 0 ; }' )" 1
rigReset
: > "$rigTmp/scenario/refuse-blocks"
rigOp "$rigLong" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin
rigPosts="$( cat "$rigTmp/scenario/posts" 2>/dev/null || echo 0 )"
rigAssert "a long post refused: its blocks tried once, then every plain-text part of it, none with blocks" \
	"$rigOpRc:$( LC_ALL=C sort "$rigTmp/scenario/kinds" | LC_ALL=C uniq -c | LC_ALL=C awk '{ printf "%s=%s ", $2, $1 ; }' ):$( [ "$rigPosts" -gt 2 ] && printf several || printf few ):$( head -1 "$rigTmp/scenario/kinds" )" "0:blocks=1 text=$rigPosts :several:blocks"
rigAssert "nothing is lost: every operation posted once, in order" "$( rigOrder "$rigPosts" )" "$( seq 1 "$rigLongCount" | LC_ALL=C tr '\n' ' ' )"
rigAssert "the first part opens the thread, every later one is in it, and one warning covers the post" \
	"$( rigYes env LC_ALL=C grep -q -F 'thread_ts' "$rigTmp/scenario/post.1" ):$( LC_ALL=C grep -l -F '"thread_ts":"1700000001.000101"' "$rigTmp/scenario"/post.[0-9]* | LC_ALL=C awk 'END { print NR ; }' ):$( LC_ALL=C grep -c 'Slack refused the blocks' "$rigTmp/op.err" ):$( LC_ALL=C grep -c -e '^SENT_MESSAGE_TS=' "$rigTmp/op.err" )" "no:$(( rigPosts - 1 )):1:1"
rigReset
: > "$rigTmp/scenario/refuse-blocks-pointer"
rigOp "$rigLines" --intern-op-event-track-post magic-tester event-track --kind feed --from-stdin
rigAssert "any block error: one that only points into the blocks goes as text too" \
	"$rigOpRc:$( LC_ALL=C tr '\n' ' ' < "$rigTmp/scenario/kinds" ):$( LC_ALL=C grep -c 'Slack refused the blocks of the feed post, part 1 of 1 (invalid_arguments)' "$rigTmp/op.err" )" '0:blocks text :1'
rigReset
: > "$rigTmp/scenario/refuse-blocks" ; : > "$rigTmp/scenario/refuse-text"
rigOp "$rigLines" --intern-op-event-track-post magic-tester event-track --kind feed --from-stdin
rigAssert "the text refused as well: the op fails, said, after the one further try" \
	"$rigOpRc:$( LC_ALL=C tr '\n' ' ' < "$rigTmp/scenario/kinds" ):$( LC_ALL=C grep -c '^⛔ ERROR: .*--intern-op-event-track-post: the feed post, part 1 of 1, was not posted' "$rigTmp/op.err" )" '1:blocks text :1'

## ---------------------------------------------------------------------------
echo "-- one collector for every post into a thread: in order, one message per 7 s, a burst collected up to Slack's limit --"
## ---------------------------------------------------------------------------
## The outbox every post bound for one channel waits in (AgentsTools.EventTrackSend.include).
## Driven here with a clock and a sender of this check's own, so the order, the pacing and
## the collection are asserted exactly and without waiting a second. The post op above and
## the spawn below go through this same outbox, with the real sender.
. "$rigLib/event-track/AgentsTools.EventTrackSend.include"
rigOutClock="$rigTmp/outbox.clock"
rigOutSends="$rigTmp/outbox.sends"
rigOutBox(){ ## channel
	MMDAPP="$rigTmp/ws" AgentsToolsEventTrackSendDir "$1"
}
rigOutRecord(){ ## channel, member, kind, lines file, fields line (may be empty) -- the record's name
	local outCh="$1" outMember="$2" outKind="$3" outLines="$4" outField="${5:-}" outBox="" outFields="" outRec=""
	outBox="$( rigOutBox "$outCh" )" || return 1
	mkdir -p "$rigTmp/outbox.src"
	outFields="$rigTmp/outbox.src/fields"
	: > "$outFields"
	## As the post op writes them: name=value, each ended by a NUL.
	[ -z "$outField" ] || printf '%s\0' "$outField" > "$outFields"
	outRec="$( MMDAPP="$rigTmp/ws" AgentsToolsEventTrackSendAppend "$outBox" "$outMember" "$outKind" "abcdef01-2345" event-track "$outCh" "" "$outFields" "$outLines" )" || :
	printf '%s' "${outRec##*/}"
}
## The sender of this check's own: each send records its moment, how many lines it carries
## and the first of them, then the lines themselves, in order.
rigOutSender(){ ## record dir
	printf 'SEND %s %s %s %s\n' "${1##*/}" "$( cat "$rigOutClock" )" "$( LC_ALL=C awk 'END { print NR + 0 ; }' "$1/lines" )" "$( LC_ALL=C awk 'NR == 1 { print ; exit ; }' "$1/lines" )" >> "$rigOutSends"
	LC_ALL=C awk '{ print "  | " $0 ; }' "$1/lines" >> "$rigOutSends"
	local outAlso
	for outAlso in "$1"/also/[0-9]* ; do
		[ -f "$outAlso/lines" ] || continue
		LC_ALL=C awk '{ print "  | " $0 ; }' "$outAlso/lines" >> "$rigOutSends"
	done
	return 0
}
rigOutSendsList(){ LC_ALL=C awk '/^SEND / { printf "%s ", $2 ; }' "$rigOutSends" ; }
rigOutStamps(){ LC_ALL=C awk '/^SEND / { printf "%s ", $3 ; }' "$rigOutSends" ; }
rigOutCounts(){ LC_ALL=C awk '/^SEND / { printf "%s ", $4 ; }' "$rigOutSends" ; }
rigOutLines(){ LC_ALL=C awk '/^  \| / { sub( /^  \| /, "" ) ; printf "%s ", $0 ; }' "$rigOutSends" ; }
printf '1000\n' > "$rigOutClock"
: > "$rigOutSends"
rigOutTmp="$rigTmp/outbox.src"
mkdir -p "$rigOutTmp"
printf 'line one\n' > "$rigOutTmp/a"
printf 'line two\n' > "$rigOutTmp/b"
printf 'line three\n' > "$rigOutTmp/c"
printf 'line four\n' > "$rigOutTmp/d"
rm -rf "$( rigOutBox C0RIGOUT )"
date(){ cat "$rigOutClock" ; }
sleep(){ printf '%s\n' "$(( $( cat "$rigOutClock" ) + ${1:-0} ))" > "$rigOutClock" ; }
rigOutRec1="$( rigOutRecord C0RIGOUT magic-tester feed "$rigOutTmp/a" )"
rigOutRec2="$( rigOutRecord C0RIGOUT magic-tester feed "$rigOutTmp/b" )"
rigOutRec3="$( rigOutRecord C0RIGOUT magic-tester notice "$rigOutTmp/c" )"
rigOutRec4="$( rigOutRecord C0RIGOUT magic-tester feed "$rigOutTmp/d" )"
MMDAPP="$rigTmp/ws" AgentsToolsEventTrackSendDrain "$( rigOutBox C0RIGOUT )" rigOutSender
unset -f date sleep
rigAssert "four posts queued, numbered in the order they were made" "$rigOutRec1:$rigOutRec2:$rigOutRec3:$rigOutRec4" '0000001:0000002:0000003:0000004'
rigAssert "everything queued for the thread is collected into ONE post behind its lead, immediate posts included: the two feed lines joined in the lead" \
	"$( rigOutSendsList ):$( rigOutCounts )" '0000001 :2 '
rigAssert "nothing jumps the queue: the notice queued third travels third, the feed line queued after it last" \
	"$( cat "$( rigOutBox C0RIGOUT )/done/0000001/group" )" '0000001 0000002 0000003 0000004'
rigAssert "every line queued is posted once, in the order it was queued, nothing lost or reordered" \
	"$( rigOutLines )" 'line one line two line three line four '
rigAssert "one message, the first, goes at once -- a feed post pulls nothing in behind it" "$( rigOutStamps )" '1000 '
rigAssert "the records collected into one post share its outcome: later arrival, same post" \
	"$( cat "$( rigOutBox C0RIGOUT )/done/0000001/group" ):$( cat "$( rigOutBox C0RIGOUT )/done/0000002/group" ):$( [ "$( cat "$( rigOutBox C0RIGOUT )/done/0000001/out" 2>/dev/null )" = "$( cat "$( rigOutBox C0RIGOUT )/done/0000002/out" 2>/dev/null )" ] && printf same || printf other )" \
	"0000001 0000002 0000003 0000004:0000001 0000002 0000003 0000004:same"
## A second window: a post with fields of its own is collected with another, whatever its
## member and kind, in the order they arrived, and the pacing carries over the window before.
printf '2000\n' > "$rigOutClock"
: > "$rigOutSends"
rigOutRec5="$( rigOutRecord C0RIGOUT magic-tester feed "$rigOutTmp/a" 'what=one' )"
rigOutRec6="$( rigOutRecord C0RIGOUT magic-tester feed "$rigOutTmp/b" 'what=two' )"
date(){ cat "$rigOutClock" ; }
sleep(){ printf '%s\n' "$(( $( cat "$rigOutClock" ) + ${1:-0} ))" > "$rigOutClock" ; }
MMDAPP="$rigTmp/ws" AgentsToolsEventTrackSendDrain "$( rigOutBox C0RIGOUT )" rigOutSender
unset -f date sleep
rigAssert "posts with fields of their own are collected into one message too: the lead and the one behind it, in order, at the pace of the window before" \
	"$( rigOutSendsList ):$( rigOutLines ):$( rigOutStamps ):$( cat "$( rigOutBox C0RIGOUT )/done/0000006/group" )" '0000005 :line one line two :2000 :0000005 0000006'
## A drain always ends. Run in the background with a bound: ended, or still running (then stopped here, every process of it).
rigOutDrainBounded(){ ## channel, sender, seconds -- ended or running
	local boundPid boundLeft="$3"
	( date(){ cat "$rigOutClock" ; } ; sleep(){ printf '%s\n' "$(( $( cat "$rigOutClock" ) + ${1:-0} ))" > "$rigOutClock" ; }
	  MMDAPP="$rigTmp/ws" AgentsToolsEventTrackSendDrain "$( rigOutBox "$1" )" "$2" ) > /dev/null 2>&1 &
	boundPid=$! ; rigProcNote "$boundPid"
	while kill -0 "$boundPid" 2> /dev/null && [ "$boundLeft" -gt 0 ] ; do command sleep 1 ; boundLeft=$(( boundLeft - 1 )) ; done
	if kill -0 "$boundPid" 2> /dev/null ; then
		## the drain and what it runs, a cat that appends to the file it reads among them
		rigProcSignalWithChildren KILL "$boundPid"
		printf running
	else
		printf ended
	fi
}
## The same record twice -- a second name for it, a link -- is never merged into itself: the drain ends, the record sent once.
printf '3000\n' > "$rigOutClock" ; : > "$rigOutSends"
rm -rf "$( rigOutBox C0RIGSELF )"
rigOutRecSelf="$( rigOutRecord C0RIGSELF magic-tester feed "$rigOutTmp/a" )"
ln -s "$( rigOutBox C0RIGSELF )/$rigOutRecSelf" "$( rigOutBox C0RIGSELF )/0000002"
rigAssert "a drain with the same record twice ends, sends it once, and the record's lines stay as queued" \
	"$( rigOutDrainBounded C0RIGSELF rigOutSender 10 ):$( rigOutSendsList ):$( LC_ALL=C grep -c '^SEND ' "$rigOutSends" ):$( pgrep -f 'event-track-send/C0RIGSELF/' > /dev/null && printf left || printf none )" \
	"ended:0000001 :1:none"
## An outbox removed while its drain runs: the drain ends with it, no process left behind.
printf '4000\n' > "$rigOutClock" ; : > "$rigOutSends"
rm -rf "$( rigOutBox C0RIGGONE )"
rigOutRecordGone1="$( rigOutRecord C0RIGGONE magic-tester feed "$rigOutTmp/a" )"
rigOutRecordGone2="$( rigOutRecord C0RIGGONE magic-tester notice "$rigOutTmp/b" )"
rigOutGoneSender(){ rigOutSender "$1" ; rm -rf "$( rigOutBox C0RIGGONE )" ; return 0 ; }
rigAssert "an outbox removed mid-drain ends its drain, and leaves no process running" \
	"$( rigOutDrainBounded C0RIGGONE rigOutGoneSender 10 ):$( rigOutSendsList ):$( pgrep -f 'event-track-send/C0RIGGONE/' > /dev/null && printf left || printf none )" \
	"ended:0000001 :none"

## EVERY POST INTO A THREAD GOES THROUGH THE OUTBOXES, AND ONLY A ROOT POST GOES DIRECT. A post into a thread is queued in its
## thread's outbox, drained there and handed to the comms outbox, which the comms reader pushes: the op makes no Slack call of its
## own. A root post is posted by the op and waited for, since its ts opens the thread its later posts name.
rigReset ; rm -rf "$rigTmp/ws/.local/cache/comms"
rigNoPush=yes rigOp /dev/null --intern-op-event-track-post magic-tester CRIGTRACK:1699999999.000001 --kind end --session-id abcdef01-2345 --field outcome=succeeded
rigAssert "a post into a thread: drained through its thread's outbox, handed to the comms outbox, no Slack call of the op's own, and posted in its thread by the push" \
	"$rigOpRc:$( ls "$rigTmp/ws/.local/agents/event-track-send/CRIGTRACK.1699999999.000001/done" 2> /dev/null | LC_ALL=C awk 'END { print NR ; }' ):$( cat "$rigTmp/ws/.local/cache/comms"/*/*/outbox.messages.txt 2> /dev/null | LC_ALL=C grep -c -F '"thread_ts":"1699999999.000001"' ):$( cat "$rigTmp/scenario/calls" 2> /dev/null | LC_ALL=C grep -c -x -F chat.postMessage ):$( rigPush ; rigCalls chat.postMessage ):$( rigYes env LC_ALL=C grep -q -F '"thread_ts":"1699999999.000001"' "$rigTmp/scenario/post.1" )" \
	"0:1:1:0:1:yes"
rigReset ; rm -rf "$rigTmp/ws/.local/cache/comms"
rigNoPush=yes rigOp "$rigLines" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin
rigAssert "a root post: posted by the op itself, its ts read back at once, and nothing handed to the comms outbox" \
	"$rigOpRc:$( rigCalls chat.postMessage ):$( LC_ALL=C grep -c -x -F 'SENT_MESSAGE_TS=1700000001.000101' "$rigTmp/op.err" ):$( cat "$rigTmp/ws/.local/cache/comms"/*/*/outbox.messages.txt 2> /dev/null | LC_ALL=C awk 'END { print NR ; }' )" \
	"0:1:1:0"
rigAssert "the window is 7 s, fixed in code, and nothing configures it" \
	"$( LC_ALL=C grep -c 'agentsEventTrackSendPaceSeconds=7' "$rigLib/event-track/AgentsTools.EventTrackSend.include" ):$( LC_ALL=C grep -r -l -e 'MDAT_EVENT_TRACK_PACE' -e 'EVENT_TRACK_PACE_SECONDS' "$rigLib" | LC_ALL=C awk 'END { print NR ; }' )" 1:0

## A QUIET CHANNEL'S IMMEDIATE POSTS COLLECT, A FEED POST DOES NOT. The window opens at the lead
## record's own arrival, so the first immediate post of a burst waits its 7 s and collects what
## arrives in it. A feed record is exempt: its poster already collected its lines, and two
## participants' feed lines never share a post. The real clock, since the window is what is measured.
rigReset
rigQuietReal(){ ## stdin file, op arguments... -- the op on the real clock, none of the short sleep
	local quietIn="$1" ; shift
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
		MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" MDAT_SPAWN_SESSION_ID=rig-sender-session RIG_SCENARIO="$rigTmp/scenario" RIG_TMP="$rigTmp" RIG_FN="$rigFn" \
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
rigAssert "two immediate posts queued half a second apart on a quiet channel: ONE message" \
	"$( cat "$rigTmp/scenario/posts" 2>/dev/null || echo 0 )" 1
rigAssert "and it carries both, having waited the window from the first one's arrival" \
	"$( [ $(( $( date +%s ) - rigQuietAt )) -ge 7 ] && printf yes || printf no ):$( rigYes env LC_ALL=C grep -q -F 'quiet/one.md' "$rigTmp/scenario/post.1" ):$( rigYes env LC_ALL=C grep -q -F 'quiet/two.md' "$rigTmp/scenario/post.1" )" yes:yes:yes
rigReset
rigQuietAt="$( date +%s )"
rigQuietReal "$rigTmp/quiet.one" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin &
sleep 0.5
rigQuietReal "$rigTmp/quiet.two" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin &
wait
rigAssert "two feed posts of one quiet channel stay two posts: a feed post pulls nothing in behind it" \
	"$( cat "$rigTmp/scenario/posts" 2>/dev/null || echo 0 ):$( rigYes env LC_ALL=C grep -q -F 'quiet/two.md' "$rigTmp/scenario/post.1" ):$( rigYes env LC_ALL=C grep -q -F 'quiet/two.md' "$rigTmp/scenario/post.2" )" 2:no:yes
rigReset
rigOp "$rigLines" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin
rigAssert "an op's post lands in its channel's outbox and notes the window it may go in" \
	"$rigOpRc:$( ls "$rigTmp/ws/.local/agents/event-track-send/CRIGTRACK" 2>/dev/null | LC_ALL=C grep -c -x -e 'next' -e 'last-send' )" "0:2"

## An oversized batch collected from two callers: the op's own burst arrives while the queued
## one waits, and both go as one stream of posts, cut at Slack's limit, in order.
rigReset
rigOutBigA="$rigTmp/outbox.big-a"
rigOutBigB="$rigTmp/outbox.big-b"
rigOutBurst(){ ## marker letter -> its lines: a member's box, then the run's, so a post reaches Slack's block limit
	LC_ALL=C awk -v part="$1" 'BEGIN { for ( n = 1 ; n <= 20 ; n++ ) {
		printf "2030-01-01T04:%02d:%02dZ TOOL Read path=/a/collect/part-%s-%03d.md -> ok 10B/1L 1ms\n", int( n / 60 ), n % 60, part, n
		printf "2030-01-01T04:%02d:%02dZ VERDICT item=rev-%s-%03d by=magic-tester text=\"accepted\"\n", int( n / 60 ), n % 60, part, n
	} ; }'
}
rigOutBurst A > "$rigOutBigA"
rigOutBurst B > "$rigOutBigB"
rigOutQueued="$( rigOutRecord CRIGTRACK magic-tester feed "$rigOutBigA" )"
rigLogBefore="$( rigLog | LC_ALL=C awk 'END { print NR ; }' )"
rigOp "$rigOutBigB" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin
rigOutPosts="$( cat "$rigTmp/scenario/posts" 2>/dev/null || echo 0 )"
rigCollectOrder(){ ## post count -> every marker, in the order the posts carry them
	local collectN
	for collectN in $( seq 1 "$1" ) ; do
		LC_ALL=C grep -o -E '(part|rev)-[AB]-[0-9]+' "$rigTmp/scenario/post.$collectN" | LC_ALL=C awk '!seen[$0]++'
	done | LC_ALL=C tr '\n' ' '
}
rigCollectWant(){ LC_ALL=C awk 'BEGIN { for ( m = 1 ; m <= 2 ; m++ ) { part = ( m == 1 ? "A" : "B" ) ; for ( n = 1 ; n <= 20 ; n++ ) printf "part-%s-%03d rev-%s-%03d ", part, n, part, n ; } ; }' ; }
rigAssert "the queued burst and the op's own are collected into one stream, cut at Slack's limit into several posts" \
	"$rigOpRc:$( [ "$rigOutPosts" -gt 1 ] && printf several || printf one ):$( LC_ALL=C grep -c -x 'blocks' "$rigTmp/scenario/kinds" )" "0:several:$rigOutPosts"
rigAssert "nothing is lost or reordered: the queued burst's lines first, then the op's, each once, in order" \
	"$( rigCollectOrder "$rigOutPosts" )" "$( rigCollectWant )"
rigAssert "every post of the collected stream still names the member it is about in its text and boxes" \
	"$( for collectN in $( seq 1 "$rigOutPosts" ) ; do LC_ALL=C grep -c -F '"sender":"magic-tester"' "$rigTmp/scenario/post.$collectN" ; done | LC_ALL=C sort -u | LC_ALL=C tr '\n' ' ' ):$( for collectN in $( seq 1 "$rigOutPosts" ) ; do LC_ALL=C grep -c -F 'magic-tester' "$rigTmp/scenario/post.$collectN" | LC_ALL=C awk '{ print ( $1 >= 1 ? "named" : "missing" ) ; }' ; done | LC_ALL=C sort -u | LC_ALL=C tr '\n' ' ' )" "1 :named "
rigAssert "and the sender is the bot, as every tracking post's is" \
	"$( rigLog | LC_ALL=C awk -F'\t' -v from="$rigLogBefore" 'NR > from && $6 == "ok" { if ( $5 == "bot" ) bot++ ; else other++ ; } END { print bot + 0 ":" other + 0 ; }' )" "$rigOutPosts:0"
## Two callers, two members, two kinds, one with fields: the immediate post and the feed line queued behind it are ONE message, in the order they arrived, each
## member named in its own box.
rigReset
rigOutSmall="$rigTmp/outbox.small"
printf '2030-01-01T04:00:01Z TOOL Read path=/a/collect/part-S-001.md -> ok 10B/1L 1ms\n' > "$rigOutSmall"
rigOutRecord CRIGTRACK magic-developer notice "$rigOutTmp/c" 'what=refused-one' > /dev/null
rigLogBefore="$( rigLog | LC_ALL=C awk 'END { print NR ; }' )"
rigOp "$rigOutSmall" --intern-op-event-track-post magic-tester event-track --kind feed --session-id abcdef01-2345 --from-stdin
rigAssert "a notice with fields queued by one member and a feed line posted by another go as ONE message" \
	"$rigOpRc:$( cat "$rigTmp/scenario/posts" 2>/dev/null || echo 0 )" "0:1"
rigAssert "both members are named in it, the one queued first before the other" \
	"$( LC_ALL=C grep -c -F 'magic-developer' "$rigTmp/scenario/post.1" ):$( LC_ALL=C grep -c -F 'magic-tester' "$rigTmp/scenario/post.1" ):$( LC_ALL=C awk '{ d = index( $0, "magic-developer" ) ; t = index( $0, "magic-tester" ) ; print ( d > 0 && t > d ? "in-order" : "out-of-order" ) ; }' "$rigTmp/scenario/post.1" )" "1:1:in-order"
rigAssert "the sender is the bot, and the post is logged once as sent" \
	"$( rigLog | LC_ALL=C awk -F'\t' -v from="$rigLogBefore" 'NR > from && $6 == "ok" && $5 == "bot" { n++ ; } END { print n + 0 ; }' )" "1"
## ---------------------------------------------------------------------------
echo "-- a spawn announces itself once, resolved first; what comes later is a reply --"
## ---------------------------------------------------------------------------
## The console the proxy starts: the strings its vintage guard looks for, then a launch on
## the CLI RIG_LAUNCH_CLI names, which a real console would only do on a fallback.
printf '%s\n' '#!/usr/bin/env bash' \
	'## cli-configured MDAT_SPAWN_LAUNCH_MARKER --cli) stand-in: launches RIG_LAUNCH_CLI.' \
	'cat > /dev/null' \
	'printf "%s\n" "${RIG_LAUNCH_CLI:-rig-cli}" > "$MDAT_SPAWN_LAUNCH_MARKER"' \
	'printf "📦 SubagentHandback\n"' > "$rigTmp/ws/DistroAgentsConsole.sh"
chmod +x "$rigTmp/ws/DistroAgentsConsole.sh"
printf 'RIG-SPAWN-BRIEF\n' > "$rigTmp/spawn.brief"
rigEnvFile="$rigTmp/ws/.local/.agents/magic-team.agent.env"
## No conversation is set for magic-team in the spawns below: a spawn that joins a session
## with no session thread would open one there, and say that it joined, and this check is of
## the tracking posts alone (the session thread is AgentsSpawnTrackingPlaceCheck's).
LC_ALL=C grep -v '^SLACK_CHANNEL_MAGIC_TEAM=' "$rigEnvFile" > "$rigTmp/agent.env.base"
## No parent session: env -i, so the spawn is a lone one: it has its event-track thread, and no session thread.
## Given a parent spawn id and a session, it is spawned from that parent and joins that session instead.
## The member spawned is rigSpawnMember, magic-tester where it is not set. Its dispatch options
## are rigSpawnArgs: no dispatch document where nothing else is asked.
rigSpawnArgs=( --dispatch-doc:none )
rigSpawn(){ ## the CLI the stand-in launches[, parent spawn id, session id] -- stdout to op.out, stderr to op.err, rc to rigOpRc
	local spawnThreadArg="--session-thread:event-track"
	rigOpRc=0
	[ -z "${3:-}" ] || spawnThreadArg=""
	env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigOpPath" \
		MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
		MDAT_SKILLSET_ROOT="$rigTmp/skills" RIG_SCENARIO="$rigTmp/scenario" RIG_TMP="$rigTmp" RIG_FN="$rigFn" RIG_LAUNCH_CLI="$1" \
		RIG_THREAD_ARG="$spawnThreadArg" RIG_MEMBER="${rigSpawnMember:-magic-tester}" ${2:+"MDAT_SPAWN_SESSION_ID=$2"} ${3:+"MDAT_SESSION_ID=$3"} \
		bash -c '
			case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
			case "$MDAT_DATA_ROOT" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MDAT_DATA_ROOT outside the rig tree" >&2 ; exit 99 ;; esac
			case "$( command -v curl )" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: curl is not the rig fake" >&2 ; exit 99 ;; esac
			cd "$MMDAPP" && exec bash "$RIG_FN" --intern-op-agent-spawn-proxy "$RIG_MEMBER" "$@" --wait ${RIG_THREAD_ARG:+"$RIG_THREAD_ARG"} --context rig-spawn-track
		' rig ${rigSpawnArgs[@]+"${rigSpawnArgs[@]}"} < "$rigTmp/spawn.brief" > "$rigTmp/op.out" 2> "$rigTmp/op.err" || rigOpRc=$?
	rigPush
}
## The posts in the order they were made, one line each: n, thread_ts or "root", and its first label.
rigPostsMade(){
	local madeN madeTotal madeThread
	madeTotal="$( cat "$rigTmp/scenario/posts" 2>/dev/null || echo 0 )"
	for madeN in $( seq 1 "$madeTotal" ) ; do
		madeThread="$( LC_ALL=C sed -n 's/.*"thread_ts":"\([0-9.]*\)".*/\1/p' "$rigTmp/scenario/post.$madeN" | sed -n 1p )"
		printf '%s %s %s\n' "$madeN" "${madeThread:-root}" \
			"$( LC_ALL=C grep -o -e '🚀 session start' -e '▶️ run start' -e '⚠️ notice' -e '🏁 run end' -e '📦 handback' -e '🚫 refusal' -e '✅ permission granted' -e '📋 board housekeeping' "$rigTmp/scenario/post.$madeN" | sed -n 1p | LC_ALL=C tr ' ' '_' )"
	done
}

rigReset
{ cat "$rigTmp/agent.env.base" ; printf 'SPAWN_TIER_NORMAL=rig-cli\n' ; } > "$rigEnvFile" ; printf 'PRESET_CLI_SERVICE=rig-cli\n' > "${rigEnvFile%/*}/preset-rig-cli.agent.env"
rigSpawn rig-cli
rigAssert "the spawn ran and launched"                    "$rigOpRc:$( LC_ALL=C grep -c '^LAUNCHED=true$' "$rigTmp/op.out" )" 0:1
rigAssert "one start post, the first post, a root, with the CLI resolved before it: no placeholder" \
	"$( rigPostsMade | LC_ALL=C awk '$3 == "🚀_session_start" { print $1 ":" $2 ; }' ):$( LC_ALL=C grep -l -F '🤖 configured' "$rigTmp/scenario"/post.[0-9]* 2>/dev/null | LC_ALL=C awk 'END { print NR ; }' )" "1:root:0"
rigAssert "the root opens with the session's box, its title the session and its subtitle one date, then the starter's own run box, and nothing outside the boxes" \
	"$( rigBoxes "$rigTmp/scenario/post.1" | LC_ALL=C grep '^BOX ' | rigMask | LC_ALL=C sed -E 's/`[0-9a-f]{8}`/`<id>`/' | LC_ALL=C tr '\n' '|' ):$( rigShape "$rigTmp/scenario/post.1" )" 'BOX [thread] session `<id>` | <date {ago}>|BOX [bust_in_silhouette] magic-tester (run `<id>`) | <date {date_short_pretty} at {time}>|:0:0:0:0:0'
rigAssert "the session's box says who started it, and names no session thread, since a session that starts alone has none: a tracking thread is never one; the run's box the resolved CLI, how it runs, and everything else settled before it" \
	"$( rigYes env LC_ALL=C grep -q -F '"text":"🚀 session start — by *magic-tester*"' "$rigTmp/scenario/post.1" ):$( LC_ALL=C grep -c -F 'session thread' "$rigTmp/scenario/post.1" ):$( rigYes env LC_ALL=C grep -q -F '"text":"▶️ run start\n🤖 rig-cli · runs: native · wait: true · dispatch: `none`"' "$rigTmp/scenario/post.1" )" yes:0:yes
rigAssert "and leaves out what is not known, with no placeholder" "$( LC_ALL=C grep -c -e 'tier: -' -e 'routine: -' -e ': - ' "$rigTmp/scenario/post.1" )" 0
rigAssert "a compact root: each id its first 8 characters, in its box's title, the starter's run id the session's own; no parent when there is none, no tracking name that is the session's own, no output, receipt or context" \
	"$( rigBoxes "$rigTmp/scenario/post.1" | LC_ALL=C grep '^BOX ' | LC_ALL=C grep -o -E '`[0-9a-f]{8}`' | LC_ALL=C sort -u | LC_ALL=C awk 'END { print NR ; }' ):$( LC_ALL=C grep -c -e 'parent: ' -e 'tracking: ' -e 'output: ' -e 'receipt: ' -e 'context: ' -e 'spawn: ' -e 'joined `' "$rigTmp/scenario/post.1" )" 1:0
rigAssert "when it started is a date token, sent as one: unescaped, in its context" \
	"$( rigBoxes "$rigTmp/scenario/post.1" | LC_ALL=C grep -c -E '^~ .* · started: <!date\^[0-9]+\^\{date_num\} \{time\}\|[0-9: -]+ UTC>$' ):$( LC_ALL=C grep -c -e '&lt;!date' "$rigTmp/scenario/post.1" )" 1:0
rigAssert "no chat.update call is ever made"              "$( rigCalls chat.update )" 0
rigAssert "the launch agreed with it, so the only reply is the end post, in its thread" \
	"$( rigPostsMade | LC_ALL=C awk 'NR > 1 { printf "%s %s ", $2, $3 ; }' )" "1700000001.000101 🏁_run_end "

rigReset
{ cat "$rigTmp/agent.env.base" ; printf 'SPAWN_TIER_NORMAL=scaleway\nSPAWN_HARNESS_TIER=light\n' ; } > "$rigEnvFile" ; printf 'PRESET_CLI_SERVICE=scaleway\n' > "${rigEnvFile%/*}/preset-scaleway.agent.env"
rigSpawn rig-other
rigAssert "a harness leg: the start post says so, with its tier" \
	"$rigOpRc:$( rigYes env LC_ALL=C grep -q -F '\n🤖 scaleway · runs: harness · tier: light · wait: true · dispatch: `none`' "$rigTmp/scenario/post.1" )" 0:yes
rigAssert "a fact learned after the start (another CLI launched) is a reply in its thread, never an edit" \
	"$( rigCalls chat.update ):$( rigPostsMade | LC_ALL=C awk '$3 == "⚠️_notice" { print $2 ; }' ):$( rigYes env LC_ALL=C grep -q -F '⚠️ notice: launched on rig-other, not on scaleway as resolved for the start post' "$rigTmp/scenario/post.2" )" \
	"0:1700000001.000101:yes"
rigAssert "the root post comes before any reply: the start, then the launch fact, then the end, each later one in the root's thread" \
	"$( rigPostsMade | LC_ALL=C awk '{ printf "%s %s %s; ", $1, $2, $3 ; }' )" \
	"1 root 🚀_session_start; 2 1700000001.000101 ⚠️_notice; 3 1700000001.000101 🏁_run_end; "

echo "-- a joining spawn's start entry names the session it joined, and the parent only where it differs from the session --"
rigJoinSession="154edb9e-3291-4654-a4bf-c15968a2c588"
## The thread records the spawns above left, each a session of its own: none is this session's.
rigThreadsBefore="$( ls "$rigTmp/ws/.local/agents/sessions"/*/event-track.thread 2>/dev/null | LC_ALL=C awk 'END { print NR ; }' )"
rigReset
{ cat "$rigTmp/agent.env.base" ; printf 'SPAWN_TIER_NORMAL=rig-cli\n' ; } > "$rigEnvFile" ; printf 'PRESET_CLI_SERVICE=rig-cli\n' > "${rigEnvFile%/*}/preset-rig-cli.agent.env"
rigSpawn rig-cli "$rigJoinSession" "$rigJoinSession"
rigAssert "spawned from the session's own spawn: the session it joined, short, no parent or tracking that only repeat it, and nothing of the session's own: no session box, no session thread" \
	"$rigOpRc:$( rigYes env LC_ALL=C grep -q -F '"text":"▶️ run start · joined `154edb9e`\n🤖 rig-cli' "$rigTmp/scenario/post.1" ):$( LC_ALL=C grep -c -e 'parent: ' -e 'tracking: ' -e 'session start' -e '🧵' -e '"name":"thread"' "$rigTmp/scenario/post.1" )" 0:yes:0
rigAssert "its session had no thread, so its start entry opened one, recorded as the session's and under no id of its own" \
	"$( rigYes env LC_ALL=C grep -q -F 'thread_ts' "$rigTmp/scenario/post.1" ):$( cat "$rigTmp/ws/.local/agents/sessions/$rigJoinSession/event-track.thread" 2>/dev/null ):$( ls "$rigTmp/ws/.local/agents/sessions"/*/event-track.thread 2>/dev/null | LC_ALL=C grep -c -v "/$rigJoinSession/" )" "no:CRIGTRACK:1700000001.000101:$rigThreadsBefore"
rigReset
rigSpawn rig-cli "3f2488f9-2c54-4b8c-9f92-f1e330e00d14" "$rigJoinSession"
rigAssert "spawned from another spawn in it: that parent is kept, short, and its start entry is a reply in the session's thread" \
	"$rigOpRc:$( rigYes env LC_ALL=C grep -q -F '"text":"parent: `3f2488f9`' "$rigTmp/scenario/post.1" ):$( rigYes env LC_ALL=C grep -q -F '"thread_ts":"1700000001.000101"' "$rigTmp/scenario/post.1" )" 0:yes:yes
cp "$rigTmp/agent.env.base" "$rigEnvFile"

## ---------------------------------------------------------------------------
echo "-- one event-track thread per coworking session: every participant posts into it, each one's run its own --"
## ---------------------------------------------------------------------------
## Two participants of one session, on different members, CLIs and tiers: magic-coordinator
## starts it on rig-cli (native), magic-tester joins on scaleway (harness, tier light) and is
## launched on rig-other. Then a third spawn that starts a session of its own.
printf -- '---\nmaintainers: rig\n---\nrig identity\n' > "$rigTmp/skills/magic-coordinator/magic-coordinator.basic.md"
rigStore="$rigTmp/ws/.local/agents"
rigReset
{ cat "$rigTmp/agent.env.base" ; printf 'SPAWN_TIER_NORMAL=rig-cli\n' ; } > "$rigEnvFile" ; printf 'PRESET_CLI_SERVICE=rig-cli\n' > "${rigEnvFile%/*}/preset-rig-cli.agent.env"
rigSpawnMember=magic-coordinator rigSpawn rig-cli
rigCow="$( LC_ALL=C sed -n 's/^SESSION_ID=//p' "$rigTmp/op.out" | sed -n 1p )"
[ -n "$rigCow" ] && [ -f "$rigStore/spawned/$rigCow/$rigCow.spawn.md" ] || rigRefuse "the rig did not start a coworking session: $( LC_ALL=C grep -m1 ERROR "$rigTmp/op.err" )"
{ cat "$rigTmp/agent.env.base" ; printf 'SPAWN_TIER_NORMAL=scaleway\nSPAWN_HARNESS_TIER=light\n' ; } > "$rigEnvFile" ; printf 'PRESET_CLI_SERVICE=scaleway\n' > "${rigEnvFile%/*}/preset-scaleway.agent.env"
rigSpawnMember=magic-tester rigSpawn rig-other "$rigCow" "$rigCow"
rigJoiner="$( ls "$rigStore/spawned/$rigCow"/*.spawn.md 2>/dev/null | LC_ALL=C sed -e 's:.*/::' -e 's:\.spawn\.md$::' | LC_ALL=C grep -v -x -F "$rigCow" | sed -n 1p )"
[ -n "$rigJoiner" ] || rigRefuse "the rig's second spawn did not join the session's sandbox: $( LC_ALL=C grep -m1 ERROR "$rigTmp/op.err" )"
rigCowThread="1700000001.000101"
rigAssert "two spawns in one session share one thread: the starter's start is its first post, and everything after is a reply in it, the joiner's start too" \
	"$( rigPostsMade | LC_ALL=C awk '{ printf "%s %s %s; ", $1, $2, $3 ; }' )" \
	"1 root 🚀_session_start; 2 $rigCowThread 🏁_run_end; 3 $rigCowThread ▶️_run_start; 4 $rigCowThread ⚠️_notice; 5 $rigCowThread 🏁_run_end; "
rigAssert "the thread has one record, keyed by the session's id: the joiner has none of its own, and the shared sandbox holds no pointer to it" \
	"$( cat "$rigStore/sessions/$rigCow/event-track.thread" 2>/dev/null ):$( [ -e "$rigStore/sessions/$rigJoiner/event-track.thread" ] && printf own || printf none ):$( [ -e "$rigStore/spawned/$rigCow/event-track.thread" ] && printf pointer || printf none )" \
	"CRIGTRACK:$rigCowThread:none:none"
rigAssert "both spawn records name that one thread" \
	"$( LC_ALL=C grep -h '^agent-log-thread: ' "$rigStore/spawned/$rigCow/$rigCow.spawn.md" "$rigStore/spawned/$rigCow/$rigJoiner.spawn.md" | LC_ALL=C sort -u )" "agent-log-thread: CRIGTRACK:$rigCowThread"
## What each post shows, as its boxes: `BOX …` headers, lines, `~ ` context lines.
rigPostBoxes(){ ## post number
	rigBoxes "$rigTmp/scenario/post.$1" | rigMask | LC_ALL=C tr '\n' '|'
}
rigAssert "the first post: the session's box holds its id and who started it, and nothing of a run -- no CLI, tier or host is the session's" \
	"$( rigBoxes "$rigTmp/scenario/post.1" | LC_ALL=C awk 'NR > 1 && /^BOX / { exit ; } { print ; }' | rigMask | LC_ALL=C tr '\n' '|' )" \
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
cp "$rigTmp/agent.env.base" "$rigEnvFile"

echo "   the feed: one poster per participant, both into the session's thread"
## Each participant's own buffer and poster, as a spawn proxy that asks for its own poster starts them (MDAT_SPAWN_PROXY_OWN_FEED). Their lines are
## written interleaved; the joiner's model line and restart are immediate lines of its run.
rigFeedBefore="$( cat "$rigTmp/scenario/posts" 2>/dev/null || echo 0 )"
env -i MDAT_WORKSPACE_MODE=team-rig HOME="$rigTmp/home" PATH="$rigTmp/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
	MMDAPP="$rigTmp/ws" MDAT_DATA_ROOT="$rigTmp/data" MDLT_ORIGIN="$MDLT_ORIGIN" MDLT_OPTION="--run-from-path $MDLT_ORIGIN" \
	MDAT_SKILLSET_ROOT="$rigTmp/skills" RIG_SCENARIO="$rigTmp/scenario" RIG_TMP="$rigTmp" RIG_A="$rigCow" RIG_B="$rigJoiner" RIG_THREAD="CRIGTRACK:$rigCowThread" MDAT_SPAWN_PROXY_OWN_FEED=yes \
	bash -c '
		case "$MMDAPP" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: MMDAPP outside the rig tree" >&2 ; exit 99 ;; esac
		case "$( command -v curl )" in "$RIG_TMP"/*) ;; *) echo "RIG-GUARD: curl is not the rig fake" >&2 ; exit 99 ;; esac
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-test/check-fixtures/rig-processes.include.sh" || { echo "RIG-GUARD: the process helper of the rig is missing from the package" >&2 ; exit 99 ; }
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/event-track/AgentsTools.EventTrackFeed.include"
		AgentsEventTrackFeedOpen "$RIG_A" "$RIG_THREAD" ; AgentsEventTrackFeedOpen "$RIG_B" "$RIG_THREAD"
		AgentsEventTrackFeedRun "$RIG_A" magic-coordinator "$RIG_THREAD" & feedA=$!
		AgentsEventTrackFeedRun "$RIG_B" magic-tester "$RIG_THREAD" & feedB=$!
		rigProcNote "$feedA" "$feedB"
		for lineNo in 1 2 3 4 ; do
			printf "2030-01-01T00:20:0%sZ TOOL Read path=/a/starter-%s.md -> ok 10B/1L 1ms\n" "$lineNo" "$lineNo" >> "$MMDAPP/.local/agents/sessions/$RIG_A/feed"
			printf "2030-01-01T00:20:0%sZ TOOL Read path=/b/joiner-%s.md -> ok 10B/1L 1ms\n" "$lineNo" "$lineNo" >> "$MMDAPP/.local/agents/sessions/$RIG_B/feed"
			sleep 1
		done
		printf "2030-01-01T00:20:05Z MODEL model=rig-model-b service=scaleway host=api.rig.example\n" >> "$MMDAPP/.local/agents/sessions/$RIG_B/feed"
		sleep 5
		printf "2030-01-01T00:20:06Z RESTART n=1 summary=10B\n" >> "$MMDAPP/.local/agents/sessions/$RIG_B/feed"
		printf "2030-01-01T00:20:07Z TOOL Read path=/a/starter-5.md -> ok 10B/1L 1ms\n" >> "$MMDAPP/.local/agents/sessions/$RIG_A/feed"
		printf "2030-01-01T00:20:07Z TOOL Read path=/b/joiner-5.md -> ok 10B/1L 1ms\n" >> "$MMDAPP/.local/agents/sessions/$RIG_B/feed"
		sleep 12
		rigProcSignal TERM "$feedA" "$feedB" || : ; wait "$feedA" "$feedB" 2>/dev/null || :
	' > "$rigTmp/feed.out" 2> "$rigTmp/feed.err"
rigPush
rigFeedPosts(){ ## -> the numbers of the posts the feed made
	local feedN feedTotal
	feedTotal="$( cat "$rigTmp/scenario/posts" 2>/dev/null || echo 0 )"
	feedN=$(( rigFeedBefore + 1 ))
	while [ "$feedN" -le "$feedTotal" ] ; do printf '%s\n' "$feedN" ; feedN=$(( feedN + 1 )) ; done
}
rigFeedOrder(){ ## file name stem -> the numbers of its lines over the feed's posts, in the order posted
	local orderN
	for orderN in $( rigFeedPosts ) ; do
		LC_ALL=C grep -o -E "$1-[0-9]+\\.md" "$rigTmp/scenario/post.$orderN" | LC_ALL=C sed -e "s/^$1-//" -e 's/\.md$//' | LC_ALL=C awk '!seen[$0]++'
	done | LC_ALL=C tr '\n' ' '
}
rigAssert "the feed made posts, every one a reply in the session's thread" \
	"$( [ "$( rigFeedPosts | LC_ALL=C grep -c . )" -ge 2 ] && printf several || printf few ):$( for rigFeedN in $( rigFeedPosts ) ; do LC_ALL=C grep -q -F "\"thread_ts\":\"$rigCowThread\"" "$rigTmp/scenario/post.$rigFeedN" || printf 'not-in-thread:%s ' "$rigFeedN" ; done )" "several:"
rigAssert "each participant's own lines are all there, once, in its own order" "$( rigFeedOrder starter ):$( rigFeedOrder joiner )" "1 2 3 4 5 :1 2 3 4 5 "
rigAssert "two participants' lines never share a post, so never a box" \
	"$( for rigFeedN in $( rigFeedPosts ) ; do LC_ALL=C grep -q -F 'starter-' "$rigTmp/scenario/post.$rigFeedN" && LC_ALL=C grep -q -F 'joiner-' "$rigTmp/scenario/post.$rigFeedN" && printf 'mixed:%s ' "$rigFeedN" ; done )" ""
rigAssert "each one's lines are in its own member's box" \
	"$( for rigFeedN in $( rigFeedPosts ) ; do rigBoxes "$rigTmp/scenario/post.$rigFeedN" | LC_ALL=C awk '/^BOX / { box = $3 ; next ; } /starter-/ { print "starter:" box ; } /joiner-/ { print "joiner:" box ; }' ; done | LC_ALL=C sort -u | LC_ALL=C tr '\n' ' ' )" \
	"joiner:magic-tester starter:magic-coordinator "
rigAssert "the joiner's model line and its restart are shown as the joiner's run: a box naming its member and its own id" \
	"$( for rigFeedN in $( rigFeedPosts ) ; do rigBoxes "$rigTmp/scenario/post.$rigFeedN" | rigMask | LC_ALL=C awk '/^BOX / { box = $0 ; next ; } /^🤖 model/ || /^♻️ restart/ { print box "|" $0 ; }' ; done | LC_ALL=C tr '\n' ';' )" \
	"BOX [bust_in_silhouette] magic-tester (run \`${rigJoiner:0:8}\`) | <date {date_short_pretty} at {time}>|🤖 model \`rig-model-b\` · scaleway on api.rig.example;BOX [bust_in_silhouette] magic-tester (run \`${rigJoiner:0:8}\`) | <date {date_short_pretty} at {time}>|♻️ restart 1 · summary 10 B;"
rigAssert "neither buffer keeps a line once its poster stopped" \
	"$( cat "$rigStore/sessions/$rigCow/feed" "$rigStore/sessions/$rigCow/feed.posting" "$rigStore/sessions/$rigJoiner/feed" "$rigStore/sessions/$rigJoiner/feed.posting" 2>/dev/null | LC_ALL=C grep -c . )" 0

echo "   the second participant's refusal, grant and housekeeping, and a session from before the rule"
rigPostNo(){ cat "$rigTmp/scenario/posts" 2>/dev/null || echo 0 ; }
rigPostThread(){ ## post number -> its thread, or root
	local threadOf
	threadOf="$( LC_ALL=C sed -n 's/.*"thread_ts":"\([0-9.]*\)".*/\1/p' "$rigTmp/scenario/post.$1" 2>/dev/null | sed -n 1p )"
	printf '%s' "${threadOf:-root}"
}
rigOp /dev/null --intern-op-permission-refusal-log magic-tester --session-id "$rigJoiner" --tool Write --target /x/rig-cow.txt --reason rig
rigCowRefusal="$( LC_ALL=C sed -n 's/^\(refusal-[0-9a-f-]*\)$/\1/p' "$rigTmp/op.out" | sed -n 1p )"
[ -n "$rigCowRefusal" ] || rigRefuse "the rig logged no refusal for the joiner: $( LC_ALL=C grep -m1 ERROR "$rigTmp/op.err" )"
rigAssert "the joiner's refusal is a reply in the session's thread, naming its member and its run" \
	"$( rigPostThread "$( rigPostNo )" ):$( rigBoxes "$rigTmp/scenario/post.$( rigPostNo )" | LC_ALL=C grep -e '^BOX ' -e '^🚫' -e '^member: ' | rigMask | LC_ALL=C tr '\n' '|' )" \
	"$rigCowThread:BOX [gear] system | run \`${rigJoiner:0:8}\` · <date {date_short_pretty} at {time}>|🚫 refusal: Permission refused · \`Write\` → \`/x/rig-cow.txt\` · 👤 magic-tester|"
rigOp /dev/null --intern-op-permission-grant-open human-owner --session-id "$rigJoiner" --refusal-id "$rigCowRefusal" --kind once
rigAssert "its grant too, where the refusal is" \
	"$( LC_ALL=C grep -c '^GRANT: once ' "$rigTmp/op.out" ):$( rigPostThread "$( rigPostNo )" ):$( rigBoxes "$rigTmp/scenario/post.$( rigPostNo )" | LC_ALL=C grep -c -F '✅ permission granted' )" "1:$rigCowThread:1"
## The sandbox the two spawns share once held a pointer file that each spawn overwrote. A
## file left there names another thread: nothing reads it.
printf 'CRIGTRACK:1700000001.000999\n' > "$rigStore/spawned/$rigCow/event-track.thread"
printf '%s\n' "export MDAT_SPAWN_SESSION_ID='$rigJoiner' MDAT_SPAWN_SANDBOX_ROOT='$rigStore/spawned/$rigCow'" \
	'. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/spawn/AgentsTools.SpawnSandbox.include"' \
	"AgentsToolsHousekeepingReport magic-tester 'housekeeping: rig-cow closed one record'" > "$rigTmp/housekeeping.script"
rigOp "$rigTmp/housekeeping.script" --intern-mcp-execute
rigAssert "the joiner's housekeeping report lands in the session's thread, found by its own id, never where a file of the shared sandbox points" \
	"$rigOpRc:$( rigPostThread "$( rigPostNo )" ):$( rigBoxes "$rigTmp/scenario/post.$( rigPostNo )" | LC_ALL=C grep -c -F 'housekeeping: rig-cow closed one record' ):$( LC_ALL=C grep -l -F '1700000001.000999' "$rigTmp/scenario"/post.[0-9]* 2>/dev/null | LC_ALL=C awk 'END { print NR ; }' )" "0:$rigCowThread:1:0"
rm -f "$rigStore/spawned/$rigCow/event-track.thread"
rigAssert "the session still has its one thread, and no participant a record of its own" \
	"$( cat "$rigStore/sessions/$rigCow/event-track.thread" 2>/dev/null ):$( [ -e "$rigStore/sessions/$rigJoiner/event-track.thread" ] && printf own || printf none )" "CRIGTRACK:$rigCowThread:none"
## A spawn of this session from before the rule: it had a thread of its own, recorded in its
## own store, and keeps posting there until it ends. Nothing it holds is rewritten.
rigOld="0000aaaa-1111-4222-8333-444455556666"
mkdir -p "$rigStore/sessions/$rigOld"
printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: magic-tester\nstatus: spawn-started\nagent-log-thread: CRIGTRACK:1700000001.000900\n---\n\n# Spawn session: %s\n' "$rigCow" "$rigOld" "$rigOld" > "$rigStore/spawned/$rigCow/$rigOld.spawn.md"
printf 'CRIGTRACK:1700000001.000900\n' > "$rigStore/sessions/$rigOld/event-track.thread"
rigOp /dev/null --intern-op-permission-refusal-log magic-tester --session-id "$rigOld" --tool Write --target /x/rig-old.txt --reason rig
rigAssert "a spawn still running on its own per-spawn record keeps posting to its own thread, and its record is as it was" \
	"$( rigPostThread "$( rigPostNo )" ):$( cat "$rigStore/sessions/$rigOld/event-track.thread" 2>/dev/null ):$( cat "$rigStore/sessions/$rigCow/event-track.thread" 2>/dev/null )" \
	"1700000001.000900:CRIGTRACK:1700000001.000900:CRIGTRACK:$rigCowThread"
## A spawn that starts a session of its own, as a sub-spawn that does not join its parent's:
## its own thread, opened by its own start post.
rigOwnBefore="$( rigPostNo )"
{ cat "$rigTmp/agent.env.base" ; printf 'SPAWN_TIER_NORMAL=rig-cli\n' ; } > "$rigEnvFile" ; printf 'PRESET_CLI_SERVICE=rig-cli\n' > "${rigEnvFile%/*}/preset-rig-cli.agent.env"
rigSpawn rig-cli
cp "$rigTmp/agent.env.base" "$rigEnvFile"
rigOwn="$( LC_ALL=C sed -n 's/^SESSION_ID=//p' "$rigTmp/op.out" | sed -n 1p )"
rigAssert "a spawn starting its own session opens its own thread: its start post is a first post, with its own session box, recorded under its own id" \
	"$( [ -n "$rigOwn" ] && [ "$rigOwn" != "$rigCow" ] && printf other || printf same ):$( rigPostThread "$(( rigOwnBefore + 1 ))" ):$( LC_ALL=C grep -c -F '"name":"thread"' "$rigTmp/scenario/post.$(( rigOwnBefore + 1 ))" ):$( cat "$rigStore/sessions/$rigOwn/event-track.thread" 2>/dev/null )" \
	"other:root:1:CRIGTRACK:1700000001.$( printf '%06d' "$(( 100 + rigOwnBefore + 1 ))" )"
rigAssert "and its end is a reply in that thread, not in the other session's" "$( rigPostThread "$( rigPostNo )" )" "1700000001.$( printf '%06d' "$(( 100 + rigOwnBefore + 1 ))" )"

## ---------------------------------------------------------------------------
echo "-- a start post says what its run is for: the spawner's own description, and the task as the records say it --"
## ---------------------------------------------------------------------------
rigRender start "$rigTmp/k-task" /dev/null what='fix the loader' task-title='Fix the vars loader' task-item=task-rig task-dispatch=dispatch-1-spawn-proxy-1 \
	task-text='The loader drops a variable. It must keep the whole value.' cli=rig-cli
rigAssert "the description on the first line, the task's title with both names, the longer text as a line of the box, then the run's facts" \
	"$( rigMask < "$rigTmp/k-task/000001" | LC_ALL=C tr '\n' '|' )" \
	'BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <date {date_short_pretty} at {time}>|▶️ run start — fix the loader|📋 Fix the vars loader · `task-rig` · `dispatch-1-spawn-proxy-1`|The loader drops a variable. It must keep the whole value.|🤖 rig-cli|'
rigAssert "the same as plain text" "$( sed -n '2,4p' "$rigTmp/k-task/000001.plain.001" | LC_ALL=C tr '\n' '|' )" \
	'▶️ run start — fix the loader|📋 Fix the vars loader · `task-rig` · `dispatch-1-spawn-proxy-1`|The loader drops a variable. It must keep the whole value.|'
rigRender start "$rigTmp/k-task-none" /dev/null cli=rig-cli
rigAssert "with no description and no task text there is no such line, and no empty one" \
	"$( rigMask < "$rigTmp/k-task-none/000001" | LC_ALL=C tr '\n' '|' ):$( LC_ALL=C grep -c -e '^$' -e '📋' "$rigTmp/k-task-none/000001.plain.001" )" \
	'BOX [bust_in_silhouette] magic-tester (run `abcdef01`) | <date {date_short_pretty} at {time}>|▶️ run start|🤖 rig-cli|:0'
## The one reader of a task in words (AgentsTools.TaskText.include), which the permission set
## post uses too: the tracked item's title and first paragraph, else the dispatch's own brief.
. "$rigLib/core/AgentsTools.TaskText.include"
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
	"$( printf -- '---\n---\n\n# T\n\n%0600d no sentence end\n' 0 | rigStoreItem "$rigTmp/data" board backlog task-rig-long.md ; AgentsToolsTaskText "$rigTmp/data/board/backlog/task-rig-long.md" | LC_ALL=C sed -n 's/^text\t//p' | LC_ALL=C awk '{ print length( $0 ) ":" ( substr( $0, length( $0 ) - 2 ) == "\342\200\246" ? "ellipsis" : "none" ) ; }' )" "483:ellipsis"
rigAssert "a description somebody gave is one line, redacted, cut as a message is" \
	"$( AgentsToolsTaskTextLine "$( printf 'first line\nsecond line %0130d' 0 )" | LC_ALL=C awk '{ print substr( $0, 1, 22 ) ":" length( $0 ) ; }' )" "first line second line:123"
## Through the spawn proxy: a spawn made for a tracked task, with the spawner's description.
rigReset
{ cat "$rigTmp/agent.env.base" ; printf 'SPAWN_TIER_NORMAL=rig-cli\n' ; } > "$rigEnvFile" ; printf 'PRESET_CLI_SERVICE=rig-cli\n' > "${rigEnvFile%/*}/preset-rig-cli.agent.env"
rigSpawnArgs=( --from-board task-rig-start.md --dispatch-doc:create --description 'fix the loader for the vars file' )
rigSpawn rig-cli
rigTaskDispatch="$( LC_ALL=C sed -n 's/^DISPATCH_ITEM=//p' "$rigTmp/op.out" | sed -n 1p )"
rigTaskSession="$( LC_ALL=C sed -n 's/^SESSION_ID=//p' "$rigTmp/op.out" | sed -n 1p )"
[ -n "$rigTaskDispatch" ] || rigRefuse "the rig's spawn made no dispatch item: $( LC_ALL=C grep -m1 ERROR "$rigTmp/op.err" )"
rigTaskDispatchFile="$( ls "$rigTmp/data/board"/*/"$rigTaskDispatch" 2>/dev/null | sed -n 1p )"
rigAssert "its start entry: the description on the first line, the task's title with both names, and the task's own text below" \
	"$( rigBoxes "$rigTmp/scenario/post.1" | LC_ALL=C awk '/^BOX / { boxNo++ ; } boxNo == 2' | LC_ALL=C sed -n '2,4p' | LC_ALL=C tr '\n' '|' )" \
	"▶️ run start — fix the loader for the vars file|📋 Fix the vars loader · \`task-rig-start\` · \`${rigTaskDispatch%.md}\`|The loader drops a variable whose value holds an equals sign. It must keep the whole value! Add a check for it. Then run the suite?|"
rigAssert "the description is kept on the dispatch record and on the spawn's record, and the session is titled by the document it was given" \
	"$( LC_ALL=C grep -c -x -F 'description: fix the loader for the vars file' "${rigTaskDispatchFile:-/dev/null}" ):$( LC_ALL=C grep -c -x -F 'description: fix the loader for the vars file' "$rigStore/spawned/$rigTaskSession/$rigTaskSession.spawn.md" ):$( LC_ALL=C grep -c -x -F "session-comment: Fix the vars loader (${rigTaskSession:0:8})" "$rigStore/spawned/$rigTaskSession/$rigTaskSession.spawn.md" )" "1:1:1"
## One that joins says what it was brought in for, from its own dispatch: no description, so
## its first line has none, and its own brief's text shows.
printf 'Check the loader against the three sample files. Report what differs.\n' > "$rigTmp/spawn.brief"
rigSpawnArgs=( --from-stdin --dispatch-doc:create )
rigSpawnMember=magic-coordinator rigSpawn rig-cli "$rigTaskSession" "$rigTaskSession"
rigJoinDispatch="$( LC_ALL=C sed -n 's/^DISPATCH_ITEM=//p' "$rigTmp/op.out" | sed -n 1p )"
rigJoinStart="$( LC_ALL=C grep -l -F 'joined `' "$rigTmp/scenario"/post.[0-9]* 2>/dev/null | sed -n 1p )"
rigAssert "a joiner's start entry shows its own: no description on its first line, its own dispatch and its own brief's text" \
	"$( rigBoxes "${rigJoinStart:-/dev/null}" | LC_ALL=C sed -n '2,4p' | LC_ALL=C tr '\n' '|' )" \
	"▶️ run start · joined \`${rigTaskSession:0:8}\`|📋 Spawn-proxy dispatch: magic-coordinator · \`${rigJoinDispatch%.md}\`|Check the loader against the three sample files. Report what differs.|"
rigAssert "and no description field is written for it: its dispatch has none, and of the session's two spawn records only the starter's has one" \
	"$( cat "$rigTmp/data/board"/*/"$rigJoinDispatch" 2>/dev/null | LC_ALL=C grep -c '^description: ' ):$( ls "$rigStore/spawned/$rigTaskSession"/*.spawn.md 2>/dev/null | LC_ALL=C awk 'END { print NR ; }' ):$( cat "$rigStore/spawned/$rigTaskSession"/*.spawn.md 2>/dev/null | LC_ALL=C grep -c '^description: ' )" "0:2:1"
rigSpawnArgs=( --dispatch-doc:none )
printf 'RIG-SPAWN-BRIEF\n' > "$rigTmp/spawn.brief"
cp "$rigTmp/agent.env.base" "$rigEnvFile"

echo "-- no request left for a real host --"
rigAssert "every call was a Slack method the fake answered" "$( cat "$rigTmp/scenario/calls" 2>/dev/null | LC_ALL=C grep -c -e '^url:' -e '^no-method$' || : )" 0


## ---------------------------------------------------------------------------
echo "-- a tracking post names the routine of the run it reports on, beside that run's member and in its metadata --"
## ---------------------------------------------------------------------------
MDAT_SKILLSET_ROOT="$rigTmp/skills" rigRender feed "$rigTmp/k-origin" "$rigTmp/lines.blocks" origin=work-duty
rigAssert "the member's own boxes carry its run's routine, another member's and the system's do not" \
	"$( rigHeaders "$rigTmp/k-origin/000001" | LC_ALL=C sed -E 's/ \| <!date.*//' | LC_ALL=C tr '\n' '|' )" \
	'BOX [bust_in_silhouette] magic-tester/work-duty|BOX [bust_in_silhouette] magic-coordinator|BOX [bust_in_silhouette] magic-tester/work-duty|BOX [bust_in_silhouette] magic-tester/work-duty (run `abcdef01`)|BOX [bust_in_silhouette] magic-tester/work-duty|BOX [gear] system|BOX [bust_in_silhouette] magic-tester/work-duty|'
rigAssert "and so do the plain-text headers" \
	"$( rigYes env LC_ALL=C grep -q '^👤 \*magic-tester\*/work-duty' "$rigTmp/k-origin/000001.plain.001" ):$( rigYes env LC_ALL=C grep -q '^👤 \*magic-coordinator\*/' "$rigTmp/k-origin/000001.plain.001" )" "yes:no"
rigOriginSid="abcdef02-2345-4000-8000-000000000002"
mkdir -p "$rigTmp/ws/.local/agents/spawned/$rigOriginSid"
printf -- '---\nsession-id: %s\nspawn-id: %s\nowner: magic-tester\nroutine: magic-tester.work-duty.routine.md\n---\n' "$rigOriginSid" "$rigOriginSid" \
	> "$rigTmp/ws/.local/agents/spawned/$rigOriginSid/$rigOriginSid.spawn.md"
rigReset
rigOp "$rigLines" --intern-op-event-track-post magic-tester event-track --kind feed --session-id "$rigOriginSid" --from-stdin
rigAssert "a post about a run with a record: its box names the run's routine, and its metadata carries it as the origin" \
	"$rigOpRc:$( rigBoxes "$rigTmp/scenario/post.1" | LC_ALL=C grep -c -F 'BOX [bust_in_silhouette] magic-tester/work-duty' ):$( rigYes env LC_ALL=C grep -q -F "\"tracking\":\"feed\",\"session\":\"$rigOriginSid\",\"origin\":\"work-duty\"}}" "$rigTmp/scenario/post.1" )" "0:1:yes"
rigQueueRc=0 ; ( MMDAPP="$rigTmp/ws" AgentsEventTrackPostQueueLines magic-tester "$rigOriginSid" CRIGTRACK 1700000000.000100 "$rigLines" feed ) > /dev/null 2>&1 || rigQueueRc=$?
rigAssert "a window queued into a thread carries the origin in its metadata too" \
	"$rigQueueRc:$( LC_ALL=C grep -rl -F "\"session\":\"$rigOriginSid\",\"origin\":\"work-duty\"}}" "$rigTmp/ws/.local/cache/comms" 2> /dev/null | LC_ALL=C wc -l | LC_ALL=C tr -d ' ' )" "0:1"
if [ "$rigFailCount" -ne 0 ] ; then
	echo "⛔ EVENT TRACK POST CHECK FAILED: $rigFailCount of $(( rigPassCount + rigFailCount )) assertion(s)" >&2 ; exit 1
fi
printf 'EVENT_TRACK_POST: OK (%d assertions, offline, rig tree only)\n' "$rigPassCount"
