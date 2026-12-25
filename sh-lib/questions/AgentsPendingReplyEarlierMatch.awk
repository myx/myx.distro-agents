#!/usr/bin/env awk
## Takes -v wantKey, wantKind, wantRefusal, wantTo, wantFirst, keyOnly, wantSession and wantMember, and the closed pending-reply records of a session as files.
## Prints `<epoch> TAB EARLIER-RECORD <id> | <verdict> | <answered-by> | <resolved-at>` for the newest record that answered the same question, and nothing where none did.
function normWords( normText ) { normText = tolower( normText ) ; gsub( /[^a-z0-9]+/, " ", normText ) ; sub( /^ /, "", normText ) ; sub( / $/, "", normText ) ; return normText ; }
function jaccardScore( leftText, rightText,   leftCount, rightCount, wordIndex, sharedCount, unionCount, leftWords, rightWords, leftSeen, sharedSeen, extraSeen ) { leftCount = split( leftText, leftWords, " " ) ; rightCount = split( rightText, rightWords, " " ) ; if ( leftCount < 5 || rightCount < 5 ) return 0
	for ( wordIndex = 1 ; wordIndex <= leftCount ; wordIndex++ ) leftSeen[leftWords[wordIndex]] = 1 ; unionCount = 0 ; for ( wordIndex in leftSeen ) unionCount++
	sharedCount = 0 ; for ( wordIndex = 1 ; wordIndex <= rightCount ; wordIndex++ ) { if ( rightWords[wordIndex] in leftSeen ) { if ( !( rightWords[wordIndex] in sharedSeen ) ) { sharedCount++ ; sharedSeen[rightWords[wordIndex]] = 1 ; } ; } else if ( !( rightWords[wordIndex] in extraSeen ) ) { unionCount++ ; extraSeen[rightWords[wordIndex]] = 1 ; } ; }
	return unionCount ? sharedCount / unionCount : 0 ; }
function judgeRecord(   judgeKind, judgeSame, judgeTaken, judgeEpoch, judgeId ) {
	judgeKind = ( headField["kind"] == "" ? "question" : headField["kind"] ) ;
	judgeSame = ( wantKey != "" && headField["question-key"] == wantKey ) || ( keyOnly == "" && length( wantFirst ) >= 12 && normWords( firstLine ) == wantFirst ) || ( keyOnly == "" && length( wantFirst ) >= 12 && jaccardScore( normWords( firstLine ), wantFirst ) >= 0.8 ) ;
	if ( headField["session-id"] != wantSession ) judgeSame = ( wantKey != "" && headField["question-key"] == wantKey && headField["owner"] == wantMember ) ;
	judgeTaken = ( headField["status"] == "reply-received" && judgeKind == wantKind && judgeSame && ( wantTo == "" || headField["address-to"] == wantTo ) ) ;
	if ( judgeTaken && judgeKind == "permission" && headField["refusal-id"] != wantRefusal && headField["verdict"] != "deny" ) { judgeTaken = 0 ; }
	judgeEpoch = headField["resolved-epoch"] + 0 ;
	if ( judgeTaken && judgeEpoch > bestEpoch + 0 ) {
		judgeId = fileName ; sub( /^.*\//, "", judgeId ) ; sub( /\.md$/, "", judgeId ) ;
		bestEpoch = judgeEpoch ; bestLine = sprintf( "EARLIER-RECORD %s | %s | %s | %s", judgeId, headField["verdict"], headField["answered-by"], headField["resolved-at"] ) ;
	} ;
} ;
BEGIN { bestEpoch = -1 ; }
FNR == 1 { if ( fileName != "" ) judgeRecord() ; fileName = FILENAME ; dashCount = 0 ; firstLine = "" ; split( "", headField ) ; }
$0 == "---" { dashCount++ ; next ; }
dashCount == 1 { colonAt = index( $0, ": " ) ; if ( colonAt > 1 ) { fieldKey = substr( $0, 1, colonAt - 1 ) ; if ( ! ( fieldKey in headField ) ) { headField[fieldKey] = substr( $0, colonAt + 2 ) ; } ; } next ; }
dashCount >= 2 && $0 !~ /^#/ && $0 !~ /^[ \t]*$/ { firstLine = $0 ; nextfile ; }
END { if ( fileName != "" ) judgeRecord() ; if ( bestLine != "" ) printf "%s\t%s\n", bestEpoch, bestLine ; }
