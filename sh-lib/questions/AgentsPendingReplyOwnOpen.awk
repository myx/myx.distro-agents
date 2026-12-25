#!/usr/bin/env awk
## Takes -v memberName and the pending-reply records as files.
## Prints the id of each record that is still reply-pending, is owned by that member and has an id that is a bare name.
function decideRecord( recordId ) {
	recordId = recordFile ; sub( /^.*\//, "", recordId ) ; sub( /\.md$/, "", recordId ) ;
	if ( recordFile != "" && statusText == "reply-pending" && ownerName == memberName && recordId ~ /^[A-Za-z0-9._][A-Za-z0-9._-]*$/ && recordId != "." && recordId != ".." ) { print recordId ; } ;
} ;
FNR == 1 { decideRecord() ; recordFile = FILENAME ; statusText = "" ; ownerName = "" ; seenStatus = 0 ; seenOwner = 0 ; stopFlag = 0 ; }
stopFlag { next ; }
/^# / { stopFlag = 1 ; next ; }
!seenStatus && index( $0, "status: " ) == 1 { statusText = substr( $0, 9 ) ; seenStatus = 1 ; }
!seenOwner && index( $0, "owner: " ) == 1 { ownerName = substr( $0, 8 ) ; seenOwner = 1 ; }
END { decideRecord() ; }
