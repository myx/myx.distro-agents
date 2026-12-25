#!/usr/bin/env awk
## Takes -v wantChannel, -v wantTs and the open pending-reply records as files.
## Prints the id of the first record whose channel is that channel and whose question ts, revision ts or thread ts is that ts.
function decideRecord() {
	if ( statusText == "reply-pending" && channelText == wantChannel && ( questionTs == wantTs || revisionTs == wantTs || threadTs == wantTs ) ) { print fileId ; foundFlag = 1 ; } ;
} ;
FNR == 1 { decideRecord() ; if ( foundFlag ) { exit ; } fileId = FILENAME ; sub( /^.*\//, "", fileId ) ; sub( /\.md$/, "", fileId ) ; statusText = "" ; channelText = "" ; questionTs = "" ; revisionTs = "" ; threadTs = "" ; stopFlag = 0 ; }
stopFlag { next ; }
/^# / { stopFlag = 1 ; next ; }
index( $0, "status: " ) == 1 { statusText = substr( $0, 9 ) ; next ; }
index( $0, "channel: " ) == 1 { channelText = substr( $0, 10 ) ; next ; }
index( $0, "question-ts: " ) == 1 { questionTs = substr( $0, 14 ) ; next ; }
index( $0, "revision-ts: " ) == 1 { revisionTs = substr( $0, 14 ) ; next ; }
index( $0, "thread-ts: " ) == 1 { threadTs = substr( $0, 12 ) ; next ; }
END { if ( ! foundFlag ) { decideRecord() ; } ; }
