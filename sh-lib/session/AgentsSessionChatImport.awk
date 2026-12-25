#!/usr/bin/env awk

# Turns one rendering of a Slack thread or conversation (AgentsSlackMessagesFormat.awk: a head line
# `<ts> | <user> |<annotations> <text>` for each message, and the lines under it) into the blocks the session chat
# file keeps (AgentsTools.SessionChat.decl.include), for the messages it does not hold yet. It writes the blocks to
# ENVIRON["chatOut"] and their index lines to ENVIRON["indexOut"], and prints nothing; the caller appends both under the file's lock.
# Files, in this order: the session's index (or an empty file), its stamps (or an empty file), the table of Slack user
# ids to names (the mention-id cache, `name=id=...`, or an empty file), the rendering.
#
#   -v channelId       the conversation the rendering is of (a message is known by <channel>:<ts>, so one held is never held twice)
#   -v threadWhere     <channel>:<thread>, the `where` of every block, as the index keeps it
#   -v blockOrigin     how these blocks come in: slack, or reply:<member>
#   -v waitMember      the member whose own Wait delivers these messages itself, `-` for none
#   -v historyBefore   epoch seconds: a message at or before it is history -- there for whoever reads the thread, never new
#                      to a floor -- and 0 for none
#   -v startLine       the line the first new header will be at in the chat file; -v startNo the number of the first new block
#
# From is the sender the tooling recorded on the message (`[sender: X]`) or else the Slack account, named by the table where
# it is there. To is the people the tooling's own header addressed (`... -> *_name_*.`), `all` where it names none; the
# body is what follows that header, or the whole text of a message with none. Every closing brace is preceded by a `;`.

function secOf(valueText) {
	sub(/\..*$/, "", valueText) ;
	if ( valueText == "" ) { valueText = "0" ; }
	return valueText + 0 ;
}

function padLeft(valueText, padWidth) {
	valueText = valueText "" ;
	while ( length(valueText) < padWidth ) { valueText = "0" valueText ; }
	return valueText ;
}

# The UTC time of an epoch, as the header of a block keeps it.
function isoOf(epochSecs,   dayCount, daySecs, shiftedDays, eraNo, eraDay, eraYear, yearNo, yearDay, monthPart, dayNo, monthNo) {
	dayCount = int(epochSecs / 86400) ;
	daySecs = epochSecs - dayCount * 86400 ;
	shiftedDays = dayCount + 719468 ;
	eraNo = int(shiftedDays / 146097) ;
	eraDay = shiftedDays - eraNo * 146097 ;
	eraYear = int((eraDay - int(eraDay / 1460) + int(eraDay / 36524) - int(eraDay / 146096)) / 365) ;
	yearNo = eraYear + eraNo * 400 ;
	yearDay = eraDay - (365 * eraYear + int(eraYear / 4) - int(eraYear / 100)) ;
	monthPart = int((5 * yearDay + 2) / 153) ;
	dayNo = yearDay - int((153 * monthPart + 2) / 5) + 1 ;
	monthNo = ( monthPart < 10 ) ? monthPart + 3 : monthPart - 9 ;
	if ( monthNo <= 2 ) { yearNo++ ; }
	return sprintf("%s-%s-%sT%s:%s:%sZ", padLeft(yearNo, 4), padLeft(monthNo, 2), padLeft(dayNo, 2), padLeft(int(daySecs / 3600), 2), padLeft(int((daySecs % 3600) / 60), 2), padLeft(daySecs % 60, 2)) ;
}

# The names a header addresses, comma-joined; `all` for @here or none.
function addresseesOf(headText,   restText, foundNames, addresseeName) {
	foundNames = "" ;
	restText = headText ;
	while ( match(restText, /\*_[^*]+_\*/) ) {
		addresseeName = substr(restText, RSTART + 2, RLENGTH - 4) ;
		restText = substr(restText, RSTART + RLENGTH) ;
		foundNames = foundNames ( foundNames == "" ? "" : "," ) addresseeName ;
	}
	return ( foundNames == "" ) ? "all" : foundNames ;
}

# Writes the pending message, if there is one.
function flushMessage(   bodyLast, lineAt, lineText, headerLine, arrowAt, toPart, endPos, toNames, firstText, hasHeader, heldKey, fromName, lineCount) {
	if ( ! pendingMessage ) { return ; }
	pendingMessage = 0 ;
	# Our own post as the comms cache stored it before Slack had it (`[local: <id>]`, ts <epoch>.000000) is no Slack message: it is held by its Slack ts.
	if ( msgLocal && msgTs ~ /\.000000$/ ) { return ; }
	heldKey = channelId ":" msgTs ;
	if ( heldKey in heldSeen ) { return ; }
	heldSeen[heldKey] = 1 ;
	firstText = msgText[1] ;
	toNames = "all" ;
	hasHeader = 0 ;
	arrowAt = index(firstText, " \342\206\222 ") ;
	if ( arrowAt > 0 ) {
		toPart = substr(firstText, arrowAt + 5) ;
		endPos = index(toPart, ". ") ;
		if ( endPos == 0 && toPart ~ /\.$/ ) { endPos = length(toPart) ; }
		if ( endPos > 0 ) {
			hasHeader = 1 ;
			toNames = addresseesOf(substr(toPart, 1, endPos - 1)) ;
			firstText = substr(toPart, endPos + 2) ;
			if ( endPos == length(toPart) ) { firstText = "" ; }
		}
	}
	msgText[1] = firstText ;
	bodyLast = msgLines ;
	while ( bodyLast > 0 && msgText[bodyLast] ~ /^[ \t\r]*$/ ) { bodyLast-- ; }
	fromName = msgSender ;
	if ( fromName == "" ) { fromName = ( msgUser in nameOf ) ? nameOf[msgUser] : msgUser ; }
	if ( fromName == "" ) { fromName = "unknown" ; }
	gsub(/ -> /, " - ", fromName) ;
	gsub(/ -> /, " - ", toNames) ;
	headerLine = isoOf(secOf(msgTs)) " " fromName " -> " toNames ":" ;
	print headerLine >> chatOut ;
	lineCount = 1 ;
	for ( lineAt = 1 ; lineAt <= bodyLast ; lineAt++ ) {
		lineText = msgText[lineAt] ;
		if ( lineAt == 1 && lineText == "" && bodyLast >= 2 ) { continue ; }
		if ( lineText ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ ) { lineText = " " lineText ; }
		print lineText >> chatOut ;
		lineCount++ ;
	}
	print "" >> chatOut ;
	# A tracking post of the tooling (`[tracking: <kind>]`) is held for whoever reads the thread and is never new to a floor, as history is: it tells
	# nobody anything the tooling did not already do. News are `handback`, a run reporting to the run that started it, and what the tooling sent that is
	# addressed to someone (`tooling` with a header naming its addressees: DISMISSED among it): that always reaches the one it is for.
	printf "%d\t%s\t%s\t%s\t%d\t%s\n", startNo, msgTs, threadWhere, ( secOf(msgTs) <= historyBefore + 0 || ( msgTracking != "" && msgTracking != "handback" && ! ( msgTracking == "tooling" && toNames != "all" ) ) ) ? "history" : blockOrigin, startLine, waitMember >> indexOut ;
	startNo++ ;
	startLine += lineCount + 1 ;
}

BEGIN {
	historyBefore += 0 ;
	chatOut = ENVIRON["chatOut"] ;
	indexOut = ENVIRON["indexOut"] ;
}

# 1: the index. A message is known by its conversation and its ts.
FILENAME == ARGV[1] {
	split($0, fieldPart, "\t") ;
	convChannel = fieldPart[3] ;
	sub(/:.*$/, "", convChannel) ;
	heldSeen[convChannel ":" fieldPart[2]] = 1 ;
	blockWhere[fieldPart[1]] = fieldPart[3] ;
	next ;
}

# 2: the stamps, `<block> <ts> <conversation:thread> <seen>`: a message the run sent is held by the ts Slack gave it.
FILENAME == ARGV[2] {
	split($0, fieldPart, "\t") ;
	if ( fieldPart[3] != "" && fieldPart[3] != "-" ) { blockWhere[fieldPart[1]] = fieldPart[3] ; }
	if ( fieldPart[2] == "" || fieldPart[2] == "-" ) { next ; }
	convChannel = blockWhere[fieldPart[1]] ;
	sub(/:.*$/, "", convChannel) ;
	heldSeen[convChannel ":" fieldPart[2]] = 1 ;
	next ;
}

# 3: the table of Slack accounts and their names.
FILENAME == ARGV[3] {
	split($0, fieldPart, "=") ;
	if ( fieldPart[1] != "" && fieldPart[2] != "" && fieldPart[2] != "-" ) { nameOf[fieldPart[2]] = fieldPart[1] ; }
	next ;
}

# 4: the rendering.
/^[0-9]+\.[0-9]+ \| / {
	flushMessage() ;
	pendingMessage = 1 ;
	msgTs = $1 ;
	restText = $0 ;
	sub(/^[0-9.]+ \| /, "", restText) ;
	msgUser = restText ;
	sub(/ \|.*$/, "", msgUser) ;
	sub(/^[^|]*\|/, "", restText) ;
	msgSender = "" ;
	msgTracking = "" ;
	msgLocal = 0 ;
	while ( match(restText, /^ \[[^]]*\]/) ) {
		annText = substr(restText, RSTART + 1, RLENGTH - 1) ;
		restText = substr(restText, RSTART + RLENGTH) ;
		if ( annText ~ /^\[tracking: / ) {
			msgTracking = annText ;
			sub(/^\[tracking: /, "", msgTracking) ;
			sub(/\]$/, "", msgTracking) ;
		}
		if ( annText ~ /^\[local: / ) { msgLocal = 1 ; }
		if ( annText ~ /^\[sender: / ) {
			msgSender = annText ;
			sub(/^\[sender: /, "", msgSender) ;
			sub(/\]$/, "", msgSender) ;
		}
	}
	sub(/^ /, "", restText) ;
	msgLines = 1 ;
	msgText[1] = restText ;
	next ;
}

pendingMessage {
	msgLines++ ;
	msgText[msgLines] = $0 ;
}

END {
	flushMessage() ;
}
