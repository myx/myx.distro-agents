#!/usr/bin/env awk
# Takes one AgentsSlackMessagesFormat.awk rendering of one thread and -v rootTs=<ts>, with the optional -v questionTag, threadCount, otherAsks, whichMark, readMode, includeOwn, callerName, alsoTs, fromUsers and askingUsers.
# Gives only what answers the message rootTs: the reactions an addressee made on it and every later reply. The message itself and anything older are dropped. Exit 1 when rootTs is absent.
# A reply starting with the number of -v questionTag=Q<n> answers it and the number is dropped. In a thread of several questions a reply with no number answers only where no other stood open, else whichMark=1 prints its head as `AMBIGUOUS-REPLY `.
# A member's send header is no part of a reply. A line under a head that reads as one of this reader's marks is printed one space in. A ts compares as seconds and a fixed-width fraction, never a float.

BEGIN {
	badUsage = 0
	rootSeen = 0
	inRoot = 0
	inOlder = 0
	## Refused before a line is read: a filter that printed nothing here would read as a thread nobody answered in.
	tagNum = questionTag
	sub(/^[Qq]/, "", tagNum)
	threadShared = ( questionTag != "" && threadCount + 0 > 1 )
	## Conversation mode: any new post counts, so the addressee check below is skipped.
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

## The formatter's `[sender: X]` annotation of one rendered line, or empty. Conversation mode skips the caller's own post by it, unless -v includeOwn=1.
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

## A post the own-post skip drops is held whole until the next head: one that dismisses the caller is printed after all, by dismissalOf of AgentsDismissalMatch.awk.
function releaseHeldOwn() {
	if ( heldOwn != "" && dismissalOf(heldOwn, callerName) ) { print heldOwn ; }
	heldOwn = ""
}

## One reply to a numbered question: replyLead is all of it ahead of its start, printed as it is, and replyText the rest of that line.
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

## A line under a reply's head, one space in where it reads as one of this reader's own marks.
function ownLine(lineText) {
	return ( lineText ~ /^(reaction on the question: |AMBIGUOUS-REPLY )/ ? " " lineText : lineText )
}

## A member's reply whose send header fills its head line starts on a line under it, so the head is held until that line is read.
function releaseHeldHead(   heldLead) {
	if ( heldHead == "" ) { return ; }
	heldLead = heldHead
	heldHead = ""
	printNumberedReply(heldLead, "", heldHeadTs)
}

## A reaction answers only when one of its users is an addressee, as a reply does.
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

## A message head line as the formatter prints it: "<ts> | <user> |<annotations> <text>". A line that is not a head belongs to the message above it.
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
	## A question asked again, changed, in its own thread (-v alsoTs): a click there answers as on the live version, and its text is dropped the same way.
	if ( alsoTs != "" && msgTs == alsoTs ) {
		inRoot = 1
		inOlder = 0
		printReactions($0)
		next
	}
	inRoot = 0
	if ( ! newerThan(msgTs, rootTs) ) { inOlder = 1 ; next ; }
	## The poster of the question never answers it, except in conversation mode, where rootTs is a floor and not a question.
	if ( ! conversationMode && rootAccount != "" && $3 == rootAccount && lineSender($0) == rootSender ) { inOlder = 1 ; next ; }
	if ( ! conversationMode && ! index( " " fromUsers " ", " " $3 " " ) ) {
		## A member with no account of its own answers under the team's one: its reply is told by the `[sender: X]` the tooling recorded, among -v fromUsers, never by the text or the send header.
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
	## Conversation mode's floor is often "now", so no message is required to be present there.
	if ( rootSeen || conversationMode ) { exit 0 ; }
	print "AgentsSlackThreadAnswers.awk: this thread rendering carries no message with ts=" rootTs " -- so it is not known to be that message thread, and whether anybody answered it is unknown. Refusing to print an empty answer set, which would read as an answer that has not arrived." > "/dev/stderr"
	exit 1
}
