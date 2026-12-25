#!/usr/bin/env awk

# Reads one AgentsSlackMessagesFormat.awk rendering of one thread and prints only
# what answers the message named by -v rootTs=<ts>. That message itself is dropped,
# and so is anything older than it -- an answer to a question is always after the
# question.
#
# Why this exists, and why the wait it feeds cannot be correct without it: a wait
# compares a rendering against a baseline, and the question-and-answer caller starts
# from an empty baseline so that an answer arriving while the send is still in flight
# counts as an arrival rather than as scenery. A rendering that carries the question
# itself is never empty, so that wait came back RECEIVED on its own question, on its
# first poll, in zero seconds. Rendering the answers only
# makes an empty baseline mean what it says, nobody has answered yet, with no
# baseline race traded against it.
#
# A reaction on the question is an answer, and often the fastest one, so the
# reaction annotations the formatter puts on that message are kept while its text is
# dropped -- only those an addressee made, the same rule a reply is held to. Its
# thread annotation is not kept: a reply is already printed here as its own line,
# and reply_count would report that same one arrival a second time.
#
# The rooted message must be present in the input. Absent, this exits 1 rather than
# printing nothing, because nothing printed reads as "nobody has answered yet" --
# which is exactly the claim that cannot be made from a rendering not known to be
# that message thread at all.
#
# ts comparison is seconds as a number and microseconds as a fixed-width string,
# never a float: at a magnitude near 1.8e9 a double cannot separate two ts a
# microsecond apart. Same rule and same reason as AgentsToolsCommsSlackTsNewerThan in
# sh-lib/slack/AgentsTools.CommsSlack.decl.include.
#
# A numbered question (-v questionTag=Q<n>, the number its post carries): a reply starting with
# this question's number answers it, and the number is dropped from what is printed so
# the reply reads as it would with none. In a thread that has held this question alone
# every other reply is printed whole, one starting with another number too. With no tag
# given, nothing here changes.
# A thread several questions share (-v threadCount=<questions it has held>
# -v otherAsks="<ts>/<state> ..." from AgentsToolsAskThreadOthers): once it has held more
# than one, a reply starting with another question's number is not printed. A reply with
# no number answers this question only where no other stood open in the thread when it came:
# where several did, no question takes it, and for a reader that asks (-v whichMark=1) its
# head is printed once as `AMBIGUOUS-REPLY `, so its author is asked which one it answers. A reaction
# answers the message it is on, as ever. Held, not open: a late reply numbered for an
# answered question never answers the one still open.
# A member's reply starts with the send header the team's own send writes ahead of every
# message, `[<mark> ]*_<from>_*[ @<alias>] → <addressees>.`: it is no part of the reply, so the
# number is the first word after it (memberSendHeaderLength, AgentsDismissalMatch.awk) -- on
# the head line, or on the first line under it that is not empty where the header fills the
# head line -- and the header stays in what is printed. Read as the reply's first word, the
# header's mark made every numbered reply of a member one with no number.
# A reply's text never stands for a mark of this rendering. `reaction on the question: ` and
# `AMBIGUOUS-REPLY ` start a line only where this reader puts them: the first ahead of every
# reply, for a click under the question, the second on the head of a reply no question takes. A
# line under a reply's head that reads as either is printed one space in (ownLine), so no reader
# of this rendering, whichever way it tells its lines apart, takes typed text for a click or for
# a reply no question takes. A line shaped like a message head is kept from text the same way a step
# earlier, by the formatter (AgentsSlackMessagesFormat.awk, ownLines).

BEGIN {
	badUsage = 0
	rootSeen = 0
	inRoot = 0
	inOlder = 0
	## Refused before a single line is read, and END is told, because a filter that
	## printed nothing here would read exactly like a thread nobody has answered in.
	tagNum = questionTag
	sub(/^[Qq]/, "", tagNum)
	threadShared = ( questionTag != "" && threadCount + 0 > 1 )
	## conversation mode: any new post counts, so the addressee check below is
	## skipped -- everyone posts through one shared Slack account today.
	conversationMode = ( readMode == "conversation" )
	otherCount = 0
	otherWords = split(otherAsks, otherWord, " ")
	for ( otherIdx = 1 ; otherIdx <= otherWords ; otherIdx++ ) {
		if ( index(otherWord[otherIdx], "/") == 0 ) { continue ; }
		otherCount++
		otherTs[otherCount] = substr(otherWord[otherIdx], 1, index(otherWord[otherIdx], "/") - 1)
		otherState[otherCount] = substr(otherWord[otherIdx], index(otherWord[otherIdx], "/") + 1)
	}
	if ( rootTs == "" ) {
		print "AgentsSlackThreadAnswers.awk: -v rootTs=<ts> is required -- with no message named there is nothing to measure an answer against" > "/dev/stderr"
		badUsage = 1
		exit 2
	}
}

function secOf(stampText) {
	sub(/\..*$/, "", stampText)
	if ( stampText == "" ) { stampText = "0" ; }
	return stampText + 0
}

function fracOf(stampText,   fracText) {
	fracText = stampText
	if ( fracText !~ /\./ ) { return "000000" ; }
	sub(/^[^.]*\./, "", fracText)
	while ( length(fracText) < 6 ) { fracText = fracText "0" ; }
	return substr(fracText, 1, 6)
}

function newerThan(candidateTs, floorTs) {
	if ( secOf(candidateTs) > secOf(floorTs) ) { return 1 ; }
	if ( secOf(candidateTs) < secOf(floorTs) ) { return 0 ; }
	if ( fracOf(candidateTs) > fracOf(floorTs) ) { return 1 ; }
	return 0
}

## The formatter's own `[sender: X]` annotation for one rendered line, or "" where
## the message carries none -- absence is never read as a match, only an actual
## name is. Conversation mode uses this to skip the caller's own post by identity
## rather than by timestamp, since the caller's own next post is still newer than
## its own floor. -v includeOwn=1 lifts that skip, for a caller that wants its own
## posts back; 0 or unset keeps the default.
function lineSender(lineText,   restText, annText, senderValue) {
	restText = lineText
	sub(/^[^|]*\| [^|]*\|/, "", restText)
	while ( match(restText, /^ \[[^]]*\]/) ) {
		annText = substr(restText, RSTART + 1, RLENGTH - 1)
		restText = substr(restText, RSTART + RLENGTH)
		if ( annText ~ /^\[sender: / ) {
			senderValue = annText
			sub(/^\[sender: /, "", senderValue)
			sub(/\]$/, "", senderValue)
			return senderValue
		}
	}
	return ""
}

## A post the own-post skip above drops is held whole (head and following lines), not
## dropped, until the next head or the end: one that dismisses the caller, tagged to it
## by another member's send header, is printed after all. Several members post under
## one team bot, so `[sender: X]` alone cannot tell a spawner's DISMISSED from the
## caller's own post. The rule is AgentsDismissalMatch.awk's dismissalOf, loaded with a
## second -f before this file by every caller.
function releaseHeldOwn() {
	if ( heldOwn != "" && dismissalOf(heldOwn, callerName) ) { print heldOwn ; }
	heldOwn = ""
}

## One reply to a numbered question, judged where it starts: <replyLead> is all of it ahead
## of that start, printed as it is, and <replyText> the rest of that line.
function printNumberedReply(replyLead, replyText, replyTs,   latestTs, latestState, otherIdx) {
	inOlder = 0
	if ( match(replyText, /^[Qq][0-9]+/) && substr(replyText, 2, RLENGTH - 1) + 0 == tagNum + 0 ) {
		replyText = substr(replyText, RLENGTH + 1)
		sub(/^[ \t]*[:.,)-]?[ \t]*/, "", replyText)
		print replyLead replyText
		return
	}
	## This question alone in its thread: every other reply is printed whole.
	if ( ! threadShared ) { print replyLead replyText ; return ; }
	if ( replyText ~ /^[Qq][0-9]+/ ) { inOlder = 1 ; return ; }
	## No number: it answers this question only where no other stood open in the thread when it came, posted above it and not yet closed.
	openOthers = 0
	for ( otherIdx = 1 ; otherIdx <= otherCount ; otherIdx++ ) {
		if ( ! newerThan(replyTs, otherTs[otherIdx]) ) { continue ; }
		## Closed at a reply's ts (the answer that closed it): open to a reply not after that answer. Closed at an epoch second: open to a reply in or before that second.
		if ( otherState[otherIdx] == "open" || ( otherState[otherIdx] ~ /^[0-9]+\.[0-9]+$/ && ! newerThan(replyTs, otherState[otherIdx]) ) || ( otherState[otherIdx] ~ /^[0-9]+$/ && secOf(replyTs) <= otherState[otherIdx] + 0 ) ) { openOthers++ ; }
	}
	if ( openOthers == 0 ) { print replyLead replyText ; return ; }
	## Several stood open: no question takes it. For a reader that asks (-v whichMark=1) its head is marked, so he is asked once which one it answers.
	if ( whichMark ) { replyText = replyLead replyText ; sub(/\n.*$/, "", replyText) ; print "AMBIGUOUS-REPLY " replyText ; }
	inOlder = 1
}

## A line under a reply's head, as it is printed: one space in where it reads as one of this
## reader's own marks, which stand at the start of a line only where this reader puts them.
function ownLine(lineText) {
	return ( lineText ~ /^(reaction on the question: |AMBIGUOUS-REPLY )/ ? " " lineText : lineText )
}

## A member's reply whose send header fills its head line starts on a line under it, so that
## head is held (with the empty lines under it) until the line the reply starts with is read.
## With no such line before the next head or the end, it is a reply with no number.
function releaseHeldHead(   heldLead) {
	if ( heldHead == "" ) { return ; }
	heldLead = heldHead
	heldHead = ""
	printNumberedReply(heldLead, "", heldHeadTs)
}

## A reaction answers only when one of its users is an addressee, the same rule a reply
## is held to. The users are the formatter's "(U1,U2)" tail of the annotation.
function reactedByAddressee(annText,   userList, userCount, userIdx, reactUser) {
	userList = annText
	sub(/^.*\(/, "", userList)
	sub(/\)\]$/, "", userList)
	userCount = split(userList, reactUser, ",")
	for ( userIdx = 1 ; userIdx <= userCount ; userIdx++ ) {
		## Never an asking account (-v askingUsers): the tooling places the answer emoji as it. Never the question's own poster either.
		if ( reactUser[userIdx] != "" && index( " " askingUsers " ", " " reactUser[userIdx] " " ) ) { continue ; }
		if ( reactUser[userIdx] != "" && reactUser[userIdx] == rootAccount ) { continue ; }
		if ( reactUser[userIdx] != "" && index( " " fromUsers " ", " " reactUser[userIdx] " " ) ) { return 1 ; }
	}
	return 0
}

## One reaction annotation with the accounts that cannot answer left out of its users: an asking account and the question's own poster.
function reactionAnswerers(annText,   annHead, userList, userCount, userIdx, reactUser, keptUsers, keptCount) {
	annHead = annText ; sub(/ x[0-9]+ \(.*$/, "", annHead)
	userList = annText ; sub(/^.*\(/, "", userList) ; sub(/\)\]$/, "", userList)
	userCount = split(userList, reactUser, ",")
	keptUsers = "" ; keptCount = 0
	for ( userIdx = 1 ; userIdx <= userCount ; userIdx++ ) {
		if ( reactUser[userIdx] == "" || reactUser[userIdx] == rootAccount || index( " " askingUsers " ", " " reactUser[userIdx] " " ) ) { continue ; }
		keptUsers = keptUsers ( keptCount ? "," : "" ) reactUser[userIdx] ; keptCount++
	}
	return annHead " x" keptCount " (" keptUsers ")]"
}

## The reactions of one message head line that an addressee made, each printed as an answer.
function printReactions(lineText,   restText, annText) {
	restText = lineText
	sub(/^[^|]*\| [^|]*\|/, "", restText)
	while ( match(restText, /^ \[[^]]*\]/) ) {
		annText = substr(restText, RSTART + 1, RLENGTH - 1)
		restText = substr(restText, RSTART + RLENGTH)
		if ( annText ~ /^\[reactions: / && reactedByAddressee(annText) ) { print "reaction on the question: " reactionAnswerers(annText) ; }
	}
}

## A message head line, in the shape the formatter prints: "<ts> | <user> |<annotations> <text>".
## Message text can carry embedded newlines, so a line that is not a head belongs to the
## message above it -- which is why what to drop is tracked as a state and not decided
## line by line.
/^[0-9]+\.[0-9]+ \| / {
	releaseHeldOwn()
	releaseHeldHead()
	msgTs = $1
	if ( msgTs == rootTs ) {
		rootSeen = 1
		inRoot = 1
		inOlder = 0
		## The question's poster: its account, and the member it was sent for where that account is the team's one.
		rootAccount = $3 ; rootSender = lineSender($0)
		printReactions($0)
		next
	}
	## A question asked again, changed, in its own thread (-v alsoTs, its first post): a click
	## there answers as one on the live version does, and its text is dropped the same way.
	if ( alsoTs != "" && msgTs == alsoTs ) {
		inRoot = 1
		inOlder = 0
		printReactions($0)
		next
	}
	inRoot = 0
	if ( ! newerThan(msgTs, rootTs) ) { inOlder = 1 ; next ; }
	## The poster of the question never answers it: a reply by its own account and its own sender is no answer. In
	## conversation mode -v rootTs is a floor, never a question, so its poster's later posts count as any post does.
	if ( ! conversationMode && rootAccount != "" && $3 == rootAccount && lineSender($0) == rootSender ) { inOlder = 1 ; next ; }
	if ( ! conversationMode && ! index( " " fromUsers " ", " " $3 " " ) ) {
		## A member with no account of its own answers under the team's one, so no account tells
		## its reply. Among the accounts that answer (-v fromUsers) it stands by its member
		## name, and its reply is told by the sender the tooling recorded on the post as it was
		## sent -- the formatter's `[sender: X]`, out of the message's own metadata -- never by a
		## name in the text, nor by the send header, which a text can imitate. An account is
		## never matched this way. The reply is printed as posted by that member.
		replySender = lineSender($0)
		if ( replySender == "" || replySender ~ /^[A-Z]/ || ! index( " " fromUsers " ", " " replySender " " ) ) { inOlder = 1 ; next ; }
		sub(/^[^|]*\| [^|]*\|/, msgTs " | " replySender " |")
	}
	if ( conversationMode && callerName != "" && ! includeOwn && lineSender($0) == callerName ) { inOlder = 1 ; heldOwn = $0 ; next ; }
	inOlder = 0
	if ( questionTag != "" ) {
		replyText = $0
		sub(/^[^|]*\| [^|]*\|/, "", replyText)
		while ( match(replyText, /^ \[[^]]*\]/) ) { replyText = substr(replyText, RSTART + RLENGTH) ; }
		sub(/^ +/, "", replyText)
		## A member's reply: its first word is the first one after its send header.
		headerLength = memberSendHeaderLength(replyText)
		if ( headerLength > 0 ) {
			replyText = substr(replyText, headerLength + 1)
			sub(/^[ \t]+/, "", replyText)
			if ( replyText == "" ) { heldHead = $0 ; heldHeadTs = msgTs ; inOlder = 1 ; next ; }
		}
		printNumberedReply(substr($0, 1, length($0) - length(replyText)), replyText, msgTs)
		next
	}
	print
	next
}

## A line under a held head: the first that is not empty is the line the reply starts with.
heldHead != "" {
	if ( $0 ~ /^[ \t]*$/ ) { heldHead = heldHead "\n" $0 ; next ; }
	heldLine = ownLine($0)
	replyText = heldLine
	sub(/^[ \t]+/, "", replyText)
	replyHead = heldHead "\n" substr(heldLine, 1, length(heldLine) - length(replyText))
	heldHead = ""
	printNumberedReply(replyHead, replyText, heldHeadTs)
	next
}

{ if ( heldOwn != "" ) heldOwn = heldOwn "\n" $0 ; if ( ! inRoot && ! inOlder ) print ownLine($0) ; }

END {
	if ( badUsage ) { exit 2 ; }
	releaseHeldOwn()
	releaseHeldHead()
	## Conversation mode's own floor is often "now", picked with no post of ours to
	## name -- never a message this thread is required to carry. The read itself
	## already succeeded by the time this runs, which is all rootSeen ever stood in
	## for outside the question-and-answer case.
	if ( rootSeen || conversationMode ) { exit 0 ; }
	print "AgentsSlackThreadAnswers.awk: this thread rendering carries no message with ts=" rootTs " -- so it is not known to be that message thread, and whether anybody answered it is unknown. Refusing to print an empty answer set, which would read as an answer that has not arrived." > "/dev/stderr"
	exit 1
}
