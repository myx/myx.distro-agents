#!/usr/bin/env awk

# Reads ONE rendering (AgentsSlackMessagesFormat.awk) of the thread, or of the conversation, of one post
# the run made, and prints what the floor of a plain Wait returns of it (AgentsToolsMemberWaitReplies,
# sh-lib/wait/AgentsTools.MemberWait.decl.include). Load AgentsDismissalMatch.awk with a first -f.
#
#   -v mode=thread     every message after -v floorTs, whoever wrote it, never the run's own: a reply is
#                      expected in the thread of a post, and any message there answers it. With -v deliver=0
#                      nothing is printed: another source of the same Wait returns the thread.
#   -v mode=channel    the messages after -v floorTs of the people the post addressed (-v addressees, spaced:
#                      an account, or a member's name, told by the sender the tooling recorded on the
#                      message) and the ones that mention the run (-v callerName). Every message after the
#                      floor counts as a sibling of the post, the run's own included, and none past
#                      -v siblingsMax is read: -v siblings is the count so far. Once it has reached the
#                      maximum the siblings are no longer watched (-v mentionsOnly=1): the read goes on from the
#                      floor, and only a message that mentions the run is printed, and nothing is counted.
#   -v threadTs        the thread read, for a caller that gives no -v mode: thread where it is -v postTs (the post
#                      opens it), else channel, since the post is a reply inside another's thread. Compared as text.
#   -v teamIds         the team's own accounts, spaced with a blank at each end (channel mode). The first message
#                      after the post from one of them that is no addressee's is another run's post: an addressee's
#                      message at or after it answers that post, so only a mention of the run is printed from it on.
#   -v callerId        the run's own Slack account, where known: a message that mentions it as <@id> mentions the run.
#   -v postTs          the post itself. It is never printed, but its line gives the reactions it has.
#   -v floorTs         only a message newer than this is new.
#   -v oursReactIds    the Slack accounts of our own that react for us, spaced (the team bot, the one the tooling
#                      reacts as): a reaction only they hold is ours, and is no input to handle.
#   -v side            a file for what the caller stores, one line each: `newest <ts>` (the newest message
#                      read after the floor, `-` for none), `siblings <count>`, and `reactions <annotations>`
#                      (those of the post, `-` for none).
#
# A message is its head line, `<ts> | <user> |<annotations> <text>`, and the lines under it. The run's own
# message is held whole and printed only where it dismisses the run (dismissalOf, as the other readers of
# a thread do). A line under a message that reads as a mark of this reader's own is printed one space in.
#
# ts comparison is seconds as a number and microseconds as a fixed-width string, never a float, as in
# AgentsSlackThreadAnswers.awk. Every closing brace is preceded by a `;` (reference/shell.md's awk axiom).

BEGIN {
	if ( mode == "" ) { mode = ( ( threadTs "" ) == ( postTs "" ) ? "thread" : "channel" ) ; }
	addressCount = split(addressees, addressWord, " ")
	newest = ""
	count = siblings + 0
	maxCount = siblingsMax + 0
	emit = 0
	heldOwn = ""
	reactions = ""
}

function secOf(v) {
	sub(/\..*$/, "", v)
	if ( v == "" ) { v = "0" ; }
	return v + 0
}

function fracOf(v,   f) {
	f = v
	if ( f !~ /\./ ) { return "000000" ; }
	sub(/^[^.]*\./, "", f)
	while ( length(f) < 6 ) { f = f "0" ; }
	return substr(f, 1, 6)
}

function newerThan(candidate, floorValue) {
	if ( secOf(candidate) > secOf(floorValue) ) { return 1 ; }
	if ( secOf(candidate) < secOf(floorValue) ) { return 0 ; }
	if ( fracOf(candidate) > fracOf(floorValue) ) { return 1 ; }
	return 0
}

## The `[sender: X]` annotation of a head line, or "" where it carries none.
function lineSender(line,   rest, ann, val) {
	rest = line
	sub(/^[^|]*\| [^|]*\|/, "", rest)
	while ( match(rest, /^ \[[^]]*\]/) ) {
		ann = substr(rest, RSTART + 1, RLENGTH - 1)
		rest = substr(rest, RSTART + RLENGTH)
		if ( ann ~ /^\[sender: / ) {
			val = ann
			sub(/^\[sender: /, "", val)
			sub(/\]$/, "", val)
			return val
		}
	}
	return ""
}

## Whether the head line is a message of one the post addressed: by the account in its user column, or by the
## member the tooling recorded as its sender.
function fromAddressee(line,   user, who, idx) {
	user = line
	sub(/^[^|]*\| /, "", user)
	sub(/ \|.*$/, "", user)
	who = lineSender(line)
	for ( idx = 1 ; idx <= addressCount ; idx++ ) {
		if ( addressWord[idx] == "-" ) { continue ; }
		if ( addressWord[idx] == user || ( who != "" && addressWord[idx] == who ) ) { return 1 ; }
	}
	return 0
}

## Whether the head line mentions the run: its member tagged in the send header's addressees, as
## `*_<member>_*` after the arrow, or written `@<member>` in the text.
function mentionsRun(line,   rest, arrow, toPart, endPos) {
	## A real Slack mention of the run's account (-v callerId, where the caller knows it): a person writing @member.
	if ( callerId != "" && index(line, "<@" callerId ">") > 0 ) { return 1 ; }
	if ( callerName == "" ) { return 0 ; }
	rest = line
	gsub(/[\r\n\t]+/, " ", rest)
	sub(/^[0-9]+\.[0-9]+ \| [^|]* \|/, "", rest)
	while ( match(rest, /^ \[[^]]*\]/) ) { rest = substr(rest, RSTART + RLENGTH) ; }
	sub(/^ +/, "", rest)
	arrow = index(rest, " → ")
	if ( arrow > 0 ) {
		toPart = substr(rest, arrow + length(" → "))
		endPos = index(toPart, ". ")
		if ( endPos > 0 ) { toPart = substr(toPart, 1, endPos - 1) ; }
		if ( index(toPart, "*_" callerName "_*") > 0 ) { return 1 ; }
	}
	return ( rest ~ ( "(^|[^A-Za-z0-9_-])@" callerName "([^A-Za-z0-9_-]|$)" ) )
}

## Whether a reaction is ours: every user it holds is one of our own accounts (-v oursReactIds, and the run's -v callerId). The
## author decides, never the emoji. Users are comma-joined, and a space is accepted too. With no list known, nothing is ours.
function reactionIsOurs(ann,   rest, users, userCount, userWord, idx) {
	if ( oursReactIds == "" && callerId == "" ) { return 0 ; }
	rest = ann
	users = rest
	sub(/^.*\(/, "", users)
	sub(/\)\]$/, "", users)
	userCount = split(users, userWord, /[, ]+/)
	if ( userCount < 1 ) { return 0 ; }
	for ( idx = 1 ; idx <= userCount ; idx++ ) {
		if ( userWord[idx] == "" ) { continue ; }
		if ( index( " " oursReactIds " " callerId " ", " " userWord[idx] " " ) == 0 ) { return 0 ; }
	}
	return 1 ;
}

## The reactions of a head line, each `[reactions: <name> x<count> (<users>)]`, spaced, and ours left out.
function reactionsOf(line,   rest, ann, found) {
	rest = line
	sub(/^[^|]*\| [^|]*\|/, "", rest)
	found = ""
	while ( match(rest, /^ \[[^]]*\]/) ) {
		ann = substr(rest, RSTART + 1, RLENGTH - 1)
		rest = substr(rest, RSTART + RLENGTH)
		if ( ann !~ /^\[reactions: / ) { continue ; }
		if ( reactionIsOurs(ann) ) { continue ; }
		found = found ( found == "" ? "" : " " ) ann ;
	}
	return found
}

function releaseHeldOwn() {
	if ( heldOwn != "" && dismissalOf(heldOwn, callerName) ) { print heldOwn ; }
	heldOwn = ""
}

/^[0-9]+\.[0-9]+ \| / {
	releaseHeldOwn()
	emit = 0
	msgTs = $1
	if ( msgTs == postTs ) {
		reactions = reactionsOf($0)
		next
	}
	## The cut is marked from the post on, below the floor too: another run's post before the floor still owns what follows it.
	if ( mode == "channel" && cutTs == "" && teamIds != "" && newerThan(msgTs, postTs) && index(teamIds, " " $3 " ") && ! fromAddressee($0) ) { cutTs = msgTs ; }
	if ( ! newerThan(msgTs, floorTs) ) { next ; }
	if ( mode == "channel" && ! mentionsOnly ) {
		if ( count >= maxCount ) { next ; }
		count++
	}
	if ( newest == "" || newerThan(msgTs, newest) ) { newest = msgTs ; }
	if ( callerName != "" && lineSender($0) == callerName ) {
		heldOwn = $0
		next
	}
	if ( mode == "channel" && ! ( ( ! mentionsOnly && fromAddressee($0) && ( cutTs == "" || newerThan(cutTs, msgTs) ) ) || mentionsRun($0) ) ) { next ; }
	if ( mode != "channel" && ! deliver ) { next ; }
	emit = 1
	print
	next
}

{
	if ( heldOwn != "" ) { heldOwn = heldOwn "\n" $0 ; next ; }
	if ( emit ) { print ( $0 ~ /^(# replies to |reactions on your post )/ ? " " $0 : $0 ) ; }
}

END {
	releaseHeldOwn()
	if ( side != "" ) {
		print "newest " ( newest == "" ? "-" : newest ) > side
		print "siblings " count > side
		print "reactions " ( reactions == "" ? "-" : reactions ) > side
	}
}
