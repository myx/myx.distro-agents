#!/usr/bin/env awk

# Prints the session thread from the session chat file:
# the blocks of the file whose conversation:thread is the session's, in the order of the file, each as the file holds it, the header,
# the body, and a blank line. Files, in this order: the session's index, the chat file. The index is not empty. Nothing is changed.
#
#   -v threadWanted  <channel>:<thread> of the session's thread
#   -v ownOnly       yes: only the caller's own traffic -- sent by the member, addressed to it (in the to of the header), or mentioning it
#   -v memberName    the caller's member name
#   -v memberId      the caller's Slack account, for a mention written as <@id>; empty for none
#
# A block that was never posted (no ts yet), a message of another conversation and a reply to a post of the run are not the thread.
# Every closing brace is preceded by a `;`.

BEGIN {
	mentionRe = "(^|[^A-Za-z0-9_-])@" memberName "([^A-Za-z0-9_-]|$)" ;
}

FILENAME == ARGV[1] {
	blockCount++ ;
	split($0, indexFields, "\t") ;
	idxNo[blockCount] = indexFields[1] + 0 ;
	idxWhere[blockCount] = indexFields[3] ;
	idxOrigin[blockCount] = indexFields[4] ;
	idxLine[blockCount] = indexFields[5] + 0 ;
	next ;
}

FILENAME == ARGV[2] {
	chatText[FNR] = $0 ;
	lineLast = FNR ;
	next ;
}

function listHas(listValue, wantedItem,   listItems, itemCount, blockAt) {
	itemCount = split(listValue, listItems, ",") ;
	for ( blockAt = 1 ; blockAt <= itemCount ; blockAt++ ) {
		if ( listItems[blockAt] == wantedItem ) { return 1 ; }
	}
	return 0 ;
}

END {
	if ( threadWanted == "" ) { exit ; }
	for ( blockAt = 1 ; blockAt <= blockCount ; blockAt++ ) {
		if ( idxWhere[blockAt] != threadWanted || idxOrigin[blockAt] ~ /^reply:/ ) { continue ; }
		endLine = ( blockAt < blockCount ) ? idxLine[blockAt + 1] - 1 : lineLast ;
		# the header: <iso-time> <senderName> -> <to>:
		headerText = chatText[idxLine[blockAt]] ;
		sub(/^[^ ]* /, "", headerText) ;
		senderName = headerText ;
		sub(/ -> .*$/, "", senderName) ;
		toList = headerText ;
		sub(/^.* -> /, "", toList) ;
		sub(/:$/, "", toList) ;
		isTaken = 1 ;
		if ( ownOnly == "yes" ) {
			isTaken = ( senderName == memberName || listHas(toList, memberName) ) ;
			for ( lineAt = idxLine[blockAt] + 1 ; ! isTaken && lineAt <= endLine ; lineAt++ ) {
				if ( chatText[lineAt] ~ mentionRe ) { isTaken = 1 ; }
				else if ( memberId != "" && index(chatText[lineAt], "<@" memberId ">") > 0 ) { isTaken = 1 ; }
			}
		}
		if ( ! isTaken ) { continue ; }
		lineStop = endLine ;
		while ( lineStop > idxLine[blockAt] && chatText[lineStop] ~ /^[ \t\r]*$/ ) { lineStop-- ; }
		for ( lineAt = idxLine[blockAt] ; lineAt <= lineStop ; lineAt++ ) { print chatText[lineAt] ; }
		print "" ;
	}
}
