## Takes the pending-reply record files, as many as given, and gives the rows of each, TAB-separated, in the order of the files. It is the one reader of the header grammar of those records (AgentsTools.Authority.decl.include writes it):
## `record <id> <status> <kind> <scope> <of> <owner> <address-to> <asked at> <verdict> <answered by> <answered at> <resolved at>` with an empty field for an absent value (`request-scope` is the scope and `request-of` the contact the
## question is about); `holder <id> <contact id>` for each `holder:` line; `answer <id> <who> <verdict> <at>` for each person with a `holder-answer: <who> <verdict> <at>` line, the last line of a person winning where they changed their answer.
function flushRecord(   holderAt, answerAt ) {
	if ( recordId == "" ) { return ; } ;
	print "record", recordId, recordStatus, recordKind, recordScope, recordOf, recordOwner, recordTo, recordAt, recordVerdict, recordBy, recordAnsweredAt, recordResolvedAt ;
	for ( holderAt = 1 ; holderAt <= holderCount ; holderAt++ ) { print "holder", recordId, holderList[ holderAt ] ; } ;
	for ( answerAt = 1 ; answerAt <= answerCount ; answerAt++ ) { print "answer", recordId, whoList[ answerAt ], verdictList[ answerAt ], atList[ answerAt ] ; } ;
	recordId = "" ;
}
function resetRecord() {
	recordId = "" ; recordStatus = "" ; recordKind = "" ; recordScope = "" ; recordOf = "" ; recordOwner = "" ; recordTo = "" ; recordAt = "" ; recordVerdict = "" ; recordBy = "" ; recordAnsweredAt = "" ; recordResolvedAt = "" ;
	holderCount = 0 ; answerCount = 0 ;
}
BEGIN { OFS = "\t" ; resetRecord() ; }
FNR == 1 { flushRecord() ; resetRecord() ; frontCount = 0 ; recordId = FILENAME ; sub( /^.*\//, "", recordId ) ; sub( /\.md$/, "", recordId ) ; }
$0 == "---" { frontCount++ ; next ; }
frontCount != 1 { next ; }
{ gsub( /\t/, " " ) ; }
index( $0, "status: " ) == 1 { recordStatus = substr( $0, 9 ) ; }
index( $0, "kind: " ) == 1 { recordKind = substr( $0, 7 ) ; }
index( $0, "owner: " ) == 1 { recordOwner = substr( $0, 8 ) ; }
index( $0, "address-to: " ) == 1 { recordTo = substr( $0, 13 ) ; }
index( $0, "request-of: " ) == 1 { recordOf = substr( $0, 13 ) ; }
index( $0, "request-scope: " ) == 1 { recordScope = substr( $0, 16 ) ; }
index( $0, "asked-at: " ) == 1 { recordAt = substr( $0, 11 ) ; }
index( $0, "verdict: " ) == 1 { recordVerdict = substr( $0, 10 ) ; }
index( $0, "answered-by: " ) == 1 { recordBy = substr( $0, 14 ) ; }
index( $0, "answered-at: " ) == 1 { recordAnsweredAt = substr( $0, 14 ) ; }
index( $0, "resolved-at: " ) == 1 { recordResolvedAt = substr( $0, 14 ) ; }
index( $0, "holder: " ) == 1 {
	split( substr( $0, 9 ), holderWord, " " ) ;
	if ( holderWord[ 1 ] != "" ) { holderList[ ++holderCount ] = holderWord[ 1 ] ; } ;
}
index( $0, "holder-answer: " ) == 1 {
	answerText = substr( $0, 16 ) ;
	split( answerText, answerWord, " " ) ;
	if ( answerWord[ 1 ] == "" ) { next ; } ;
	sub( /^[^ ]+ +[^ ]* */, "", answerText ) ;
	slotAt = 0 ;
	for ( lineAt = 1 ; lineAt <= answerCount ; lineAt++ ) { if ( whoList[ lineAt ] == answerWord[ 1 ] ) { slotAt = lineAt ; } ; } ;
	if ( slotAt == 0 ) { slotAt = ++answerCount ; } ;
	whoList[ slotAt ] = answerWord[ 1 ] ; verdictList[ slotAt ] = answerWord[ 2 ] ; atList[ slotAt ] = answerText ;
}
END { flushRecord() ; }
