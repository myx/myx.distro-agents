#!/usr/bin/awk -f
## Takes a comms outbox about to be pushed and -v pushSent, the records already posted, written as they are. After them,
## the tracking posts (activity, feed) of one session, member and kind that follow each other are joined into one message,
## up to Slack's block limit, and written after every other record. A line not of six TAB columns is written as it is.
## One-true-awk 20200816 is this fleet's floor: every line break falls right after a binary operator.

BEGIN {
	FS = "\t" ; OFS = "\t" ;
	boxLimit = 50 ;
	boxOpen = "\"blocks\":[" ;
	boxClose = "],\"thread_ts\":" ;
	groupCount = 0 ;
}

## The weight of the boxes of a payload: every block, a box's children counted.
function boxWeightOf(payloadText,    weighedText) {
	weighedText = payloadText ;
	return gsub( /\{"type":"(container|section|context|divider|header|actions|image|rich_text)"/, "&", weighedText ) + 0 ;
}

## The group in hand, put in the tracking queue (written after every other record): alone as it came, or as one joined message.
function groupFlush() {
	if ( groupCount == 0 ) return ;
	if ( groupCount == 1 ) trackQueue[ queueCount++ ] = groupLine ;
	else trackQueue[ queueCount++ ] = groupSession OFS groupBlock OFS groupMember OFS groupIdentity OFS groupMethod OFS ( groupWhy != "" ? "why=" groupWhy "\037" : "" ) groupHead groupBoxes groupTail ;
	groupCount = 0 ; groupBoxes = "" ; groupWeight = 0 ;
}

{
	if ( NR <= pushSent ) { print ; next ; }
	if ( NF != 6 || $5 != "chat.postMessage" ) { print ; next ; }
	postPayload = $6 ; postWhy = "" ;
	if ( index( postPayload, "why=" ) == 1 && index( postPayload, "\037" ) > 0 ) {
		postWhy = substr( postPayload, 5, index( postPayload, "\037" ) - 5 ) ;
		postPayload = substr( postPayload, index( postPayload, "\037" ) + 1 ) ;
	}
	boxAt = index( postPayload, boxOpen ) ;
	closeAt = index( postPayload, boxClose ) ;
	postKind = "" ;
	if ( index( postPayload, "\"tracking\":\"activity\"" ) > 0 ) postKind = "activity" ;
	else if ( index( postPayload, "\"tracking\":\"feed\"" ) > 0 ) postKind = "feed" ;
	if ( postKind == "" || boxAt == 0 || closeAt <= boxAt ) { print ; next ; }
	postBoxes = substr( postPayload, boxAt + length( boxOpen ), closeAt - boxAt - length( boxOpen ) ) ;
	postWeight = boxWeightOf( postBoxes ) ;
	if ( groupCount > 0 && $1 == groupSession && $3 == groupMember && postKind == groupKind && groupWeight + postWeight <= boxLimit ) {
		groupBoxes = groupBoxes "," postBoxes ;
		groupWeight += postWeight ;
		groupCount++ ;
		next ;
	}
	groupFlush() ;
	groupKind = postKind ;
	groupLine = $0 ; groupSession = $1 ; groupBlock = $2 ; groupMember = $3 ; groupIdentity = $4 ; groupMethod = $5 ; groupWhy = postWhy ;
	groupHead = substr( postPayload, 1, boxAt + length( boxOpen ) - 1 ) ;
	groupTail = substr( postPayload, closeAt ) ;
	groupBoxes = postBoxes ; groupWeight = postWeight ; groupCount = 1 ;
}

END {
	groupFlush() ;
	for ( queueAt = 0 ; queueAt < queueCount ; queueAt++ ) print trackQueue[ queueAt ] ;
}
