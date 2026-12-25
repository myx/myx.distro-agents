#!/usr/bin/env awk

# Reads the session chat file forward from a pointer and prints the blocks that are the floor of one member's run:
# each block ahead of a line `# via <source>` that names where it came from,
# the header, the body, and a blank line. Files, in this order: the session's index, the chat file; they are two files
# that differ, and the index is not empty.
#
#   -v afterNo      the pointer: only a block with a number past it is read
#   -v sessionId    the session whose chat file this is, for its own channel kinds: a block recorded on its
#                   printback channel (`printback:<session>`, F2.2) is its own as a block of its thread is
#   -v memberName   the reading run's member: its own posts are never its floor
#   -v readerRole   executor: every message of the session thread; participant: the ones that tag or mention the member
#   -v sessionThread  <channel>:<thread> of the session's thread, empty for none
#   -v memberId     the member's Slack account, for a mention written as <@id>; empty for none
#   -v coveredList  spaced <channel>:<thread> a source of the same Wait reads itself: their blocks are read past and not printed
#   -v pendingBefore  the UTC time (as a header keeps it) before which a post that has no ts yet is given up; empty: never given up
#   -v replySource  the name a reply to a post of the member comes by, such as replies:<session>
#   -v sideFile     a file for what the caller stores, one line each: `newest <n>` (the last block read, to be the pointer) and
#                   `delivered <count>`
#   -v filterWords  spaced words of me, here, any: the session channel's own read
#                   in place of the floor's rule for the messages of the session thread -- me: addressed to the member or mentioning it,
#                   here: addressed to all, any: every message; empty for the floor. A block of the thread the floor owes the member that
#                   the words pass over is HELD: `newest` stops in front of the first one, so the floor still gives it, and a block the
#                   words delivered beyond that point is named on a line `seen <n>`, to be marked delivered to the member, so nothing is
#                   given twice. A reply to a post of the member is never of the thread, and is held when the floor owes it.
#
# A block is delivered when it is not history, not already delivered to the member (the index's last field), not the member's
# own, and: a reply to the member's own post (origin reply:<member>) is the floor of that member alone; a message of the
# session thread is the floor of the executor, and of a participant when it names it (in a session with no thread, a message recorded `local`
# is that, and no `local` message is of a session that has a thread); a message recorded on the session's printback channel
# (`printback:<session>`, F2.2) is the session's own in a session with a thread or without one, the root-native kind having no
# thread to be the session's own by; nothing else is. A message not posted
# (no ts yet) is nobody's, and a post of another member that is not yet is not passed: the blocks behind it wait, and `newest` stays
# the block before it, until it has a ts, or is given up (`refused`, `unknown` in the place of its conversation), or its header
# is older than pendingBefore (a post the writer will still deliver reaches every floor once it is delivered). A post of
# the reading member's own stops nothing. A block whose origin is `notice` is never the floor: it is a notice the spawn proxy
# recorded for the session, and the next foreground call's digest alone surfaces it,
# one line, so the reader passes it and moves on. A block whose origin is `delivered` is a message another session sent into this
# session's thread, recorded here by its send: the chat file is the session's primary
# channel, so such a block is given from here even where a source of the same Wait reads that thread from Slack (`coveredList`), and a
# post of the reading member's own from another session, addressed to it, is no own post. The tags a header may carry after a name,
# such as `[author-run=<id>]`, are not part of the name. Every closing brace is preceded by a `;`.

function secOf(stampText) { sub(/\..*$/, "", stampText) ; return ( stampText == "" ? 0 : stampText + 0 ) ; }
function fracOf(stampText) { if ( stampText !~ /\./ ) { return "000000" ; } sub(/^[^.]*\./, "", stampText) ; return substr(stampText "000000", 1, 6) ; }
function tsNewer(leftStamp, rightStamp) { return ( secOf(leftStamp) > secOf(rightStamp) || ( secOf(leftStamp) == secOf(rightStamp) && fracOf(leftStamp) > fracOf(rightStamp) ) ) ; }

BEGIN {
	deliveredCount = 0 ;
	mentionRe = "(^|[^A-Za-z0-9_-])@" memberName "([^A-Za-z0-9_-]|$)" ;
	coveredCount = split(coveredList, coveredWord, " ") ;
	filterCount = split(filterWords, filterWord, " ") ;
	for ( filterAt = 1 ; filterAt <= filterCount ; filterAt++ ) {
		if ( filterWord[filterAt] == "me" ) { wantMe = 1 ; }
		else if ( filterWord[filterAt] == "here" ) { wantHere = 1 ; }
		else if ( filterWord[filterAt] == "any" ) { wantAny = 1 ; }
	}
	filterOn = ( filterCount > 0 ) ;
	holdAt = 0 ;
	threadTs = "" ;
}

FILENAME == ARGV[1] {
	indexCount++ ;
	split($0, fieldPart, "\t") ;
	idxNo[indexCount] = fieldPart[1] + 0 ;
	idxWhere[indexCount] = fieldPart[3] ;
	idxOrigin[indexCount] = fieldPart[4] ;
	idxLine[indexCount] = fieldPart[5] + 0 ;
	idxSeen[indexCount] = fieldPart[6] ;
	idxTs[indexCount] = fieldPart[2] ;
	if ( idxNo[indexCount] == afterNo + 1 ) { firstAt = indexCount ; }
	next ;
}

FILENAME == ARGV[2] {
	if ( firstAt > 0 && FNR >= idxLine[firstAt] ) { chatText[FNR] = $0 ; lastLine = FNR ; }
	next ;
}

# Whether the block at <blockAt> is left to the source of the same Wait that reads its thread: covered, and not a `delivered` block,
# which the session's own file gives first.
function leftToSource(blockAt) {
	return ( isCovered(idxWhere[blockAt]) && idxOrigin[blockAt] != "delivered" && idxOrigin[blockAt] !~ /^dm:/ ) ;
}

function isCovered(whereValue,   blockAt) {
	for ( blockAt = 1 ; blockAt <= coveredCount ; blockAt++ ) {
		if ( coveredWord[blockAt] == whereValue ) { return 1 ; }
	}
	return 0 ;
}

# Whether a block's conversation is the session's own: its thread, else, for a session that has none, `local` -- what the console left
# for the chat file alone: recorded with no ts and nothing posted, and the floor of a session with no thread is that file.
# The session's printback channel is its own in either case: the root-native kind has no thread, and a message on it is the
# session's whatever else the session keeps.
# A BLOCK NOBODY POSTED IS NOBODY ELSE'S TO DELIVER: with no ts, nothing of that conversation exists in Slack, so no other
# source of the same Wait can carry it, and the covered set has nothing to leave to. Reading it as covered would drop the one
# delivery a run that is already waiting has. A posted block keeps the rule as it stands.
function ownThread(whereValue) {
	if ( whereValue == "printback:" sessionId ) { return 1 ; }
	return ( sessionThread != "" ) ? ( whereValue == sessionThread ) : ( whereValue == "local" ) ;
}

# Where a block of the session's own came from, as the `# via` line names it: `local` for the console's, `printback` for the
# root-native kind's, `slack:<conversation>:<thread>` for the session thread's.
function sourceOf(whereValue) {
	if ( whereValue == "local" ) { return "local" ; }
	if ( whereValue ~ /^printback:/ ) { return "printback" ; }
	return "slack:" whereValue ;
}

function listHas(listValue, wantedItem,   listItems, itemCount, blockAt) {
	itemCount = split(listValue, listItems, ",") ;
	for ( blockAt = 1 ; blockAt <= itemCount ; blockAt++ ) {
		if ( listItems[blockAt] == wantedItem ) { return 1 ; }
	}
	return 0 ;
}

END {
	if ( firstAt == 0 ) { exit ; }
	for ( blockAt = firstAt ; blockAt <= indexCount ; blockAt++ ) {
		headLine = chatText[idxLine[blockAt]] ;
		endLine = ( blockAt < indexCount ) ? idxLine[blockAt + 1] - 1 : lastLine ;
		# the header: <iso-time> <from> -> <to>:
		headWho = headLine ;
		sub(/^[^ ]* /, "", headWho) ;
		fromName = headWho ;
		sub(/ -> .*$/, "", fromName) ;
		toNames = headWho ;
		sub(/^.* -> /, "", toNames) ;
		sub(/:$/, "", toNames) ;
		sub(/ ?\[[^]]*\]/, "", fromName) ;
		sub(/ ?\[[^]]*\]/, "", toNames) ;
		takeBlock = 0 ;
		blockOrigin = idxOrigin[blockAt] ;
		if ( blockOrigin != "history" && idxWhere[blockAt] == "-" && fromName != memberName && ! listHas(idxSeen[blockAt], memberName) && ( pendingBefore == "" || substr(headLine, 1, 20) >= pendingBefore ) ) {
			stopAt = blockAt ;
			break ;
		}
		# a post of the same member from another session (read in from its thread, addressed to it) is no own post
		selfPost = ( fromName == memberName && ! ( ( blockOrigin == "slack" || blockOrigin == "delivered" ) && listHas(toNames, memberName) ) ) ;
		if ( blockOrigin == "history" || blockOrigin == "notice" || idxWhere[blockAt] == "-" ) {
			takeBlock = 0 ;
		} else if ( listHas(idxSeen[blockAt], memberName) || selfPost ) {
			takeBlock = 0 ;
		} else if ( blockOrigin ~ /^reply:/ ) {
			takeBlock = ( blockOrigin == "reply:" memberName ) ;
			sourceName = replySource ;
		} else if ( blockOrigin ~ /^dm:/ ) {
			# A DM the session imported for one member: its floor, and only its, as a reply to its own post is.
			takeBlock = ( blockOrigin == "dm:" memberName ) ;
			sourceName = "dm" ;
		} else if ( ownThread(idxWhere[blockAt]) ) {
			sourceName = sourceOf(idxWhere[blockAt]) ;
			if ( readerRole == "executor" ) { takeBlock = 1 ; }
			else {
				takeBlock = listHas(toNames, memberName) ;
				for ( rowAt = idxLine[blockAt] + 1 ; ! takeBlock && rowAt <= endLine ; rowAt++ ) {
					if ( chatText[rowAt] ~ mentionRe ) { takeBlock = 1 ; }
					else if ( memberId != "" && index(chatText[rowAt], "<@" memberId ">") > 0 ) { takeBlock = 1 ; }
				}
			}
		}
		newestNo = idxNo[blockAt] ;
		if ( filterOn ) {
			floorOwed = ( takeBlock && ! leftToSource(blockAt) ) ;
			selectFlag = 0 ;
			if ( ! ( blockOrigin == "history" || idxWhere[blockAt] == "-" || listHas(idxSeen[blockAt], memberName) || selfPost || blockOrigin ~ /^reply:/ ) && ownThread(idxWhere[blockAt]) && ! leftToSource(blockAt) ) {
				sourceName = sourceOf(idxWhere[blockAt]) ;
				if ( wantAny ) { selectFlag = 1 ; }
				if ( wantHere && listHas(toNames, "all") ) { selectFlag = 1 ; }
				if ( wantMe && listHas(toNames, memberName) ) { selectFlag = 1 ; }
				for ( rowAt = idxLine[blockAt] + 1 ; wantMe && ! selectFlag && rowAt <= endLine ; rowAt++ ) {
					if ( chatText[rowAt] ~ mentionRe ) { selectFlag = 1 ; }
					else if ( memberId != "" && index(chatText[rowAt], "<@" memberId ">") > 0 ) { selectFlag = 1 ; }
				}
			}
			if ( ! selectFlag ) {
				if ( floorOwed && holdAt == 0 ) { holdAt = idxNo[blockAt] ; }
				continue ;
			}
			takeBlock = 1 ;
		}
		if ( ! takeBlock ) { continue ; }
		if ( leftToSource(blockAt) && idxTs[blockAt] != "-" ) { continue ; }
		## THE SESSION'S OWN THREAD'S NEWEST TS, among what this call actually delivers: a live Wait's own
		## slack:<channel>:<ts>:conversation source keeps its floor on this same unit (AgentsToolsMemberWait), never
		## on this block's own idxNo, which is local to this chat file alone and means nothing to that source.
		if ( sessionThread != "" && idxWhere[blockAt] == sessionThread && idxTs[blockAt] ~ /^[0-9]+\.[0-9]+$/ ) {
			if ( threadTs == "" || tsNewer(idxTs[blockAt], threadTs) ) { threadTs = idxTs[blockAt] ; }
		}
		stopLine = endLine ;
		while ( stopLine > idxLine[blockAt] && chatText[stopLine] ~ /^[ \t\r]*$/ ) { stopLine-- ; }
		if ( sourceName != lastSource ) { print "# via " sourceName ; lastSource = sourceName ; }
		for ( rowAt = idxLine[blockAt] ; rowAt <= stopLine ; rowAt++ ) { print ( chatText[rowAt] ~ /^# via / ) ? " " chatText[rowAt] : chatText[rowAt] ; }
		print "" ;
		deliveredCount++ ;
		deliveredNo[deliveredCount] = idxNo[blockAt] ;
		deliveredAtNo[deliveredCount] = blockAt ;
	}
	if ( sideFile != "" ) {
		pointerTo = ( filterOn && holdAt > 0 ) ? holdAt - 1 : idxNo[indexCount] ;
		if ( stopAt > 0 && idxNo[stopAt] - 1 < pointerTo ) { pointerTo = idxNo[stopAt] - 1 ; }
		print "newest " pointerTo > sideFile ;
		print "delivered " deliveredCount > sideFile ;
		## The block number of each delivered block, in order: a wait keys an eyes reaction on it.
		for ( deliveredAt = 1 ; deliveredAt <= deliveredCount ; deliveredAt++ ) {
			print "block " deliveredNo[deliveredAt] > sideFile ;
			## The conversation and ts of each delivered block a person sent that tags the member, its name among the addressees after
			## `->`: the eyes reaction a wait puts on it. A block for others, or for `all`, gets none -- each reaction is a Slack call.
			eyeAt = deliveredAtNo[deliveredAt] ;
			if ( eyeAt < 1 ) { continue ; }
			eyeFrom = chatText[idxLine[eyeAt]] ;
			sub(/^[^ ]+ /, "", eyeFrom) ;
			eyeTo = eyeFrom ;
			sub(/ -> .*$/, "", eyeFrom) ;
			if ( ! sub(/^[^ ]+ -> /, "", eyeTo) ) { eyeTo = "" ; }
			sub(/:[ \t\r]*$/, "", eyeTo) ;
			if ( index( "," eyeTo ",", "," memberName "," ) == 0 ) { continue ; }
			if ( eyeAt > 0 && idxTs[eyeAt] ~ /^[0-9]+\.[0-9]+$/ && idxWhere[eyeAt] ~ /^[CDG][A-Z0-9]+:[0-9]+\.[0-9]+$/ && eyeFrom != memberName ) {
				eyeChannel = idxWhere[eyeAt] ; sub(/:.*$/, "", eyeChannel) ;
				print "eye " eyeChannel ":" idxTs[eyeAt] > sideFile ;
			}
		}
		if ( threadTs != "" ) { print "threadts " threadTs > sideFile ; }
		for ( deliveredAt = 1 ; filterOn && deliveredAt <= deliveredCount ; deliveredAt++ ) {
			if ( deliveredNo[deliveredAt] > pointerTo ) { print "seen " deliveredNo[deliveredAt] > sideFile ; }
		}
	}
}
