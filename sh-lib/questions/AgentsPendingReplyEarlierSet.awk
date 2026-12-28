#!/usr/bin/env awk
## Takes -v wantTo (the addressee, or empty), -v bestLine and -v bestEpoch (the best row so far) and one pending-reply record as its file.
## Prints `<epoch> TAB <row>` of the better of that record and the best so far, where the record is a permission set answered, allow or deny; the newest wins, a deny at the same second. The row is `EARLIER-RECORD <id> | <verdict> | <answered-by> | <resolved-at>`.
$0 == "---" { dashCount++ ; next ; }
dashCount == 1 { colonAt = index( $0, ": " ) ; if ( colonAt > 1 ) { keyName = substr( $0, 1, colonAt - 1 ) ; if ( ! ( keyName in valueMap ) ) { valueMap[keyName] = substr( $0, colonAt + 2 ) ; } ; } next ; }
dashCount >= 2 { exit ; }
END {
	takenFlag = ( valueMap["status"] == "reply-received" && valueMap["kind"] == "permission-set" && ( valueMap["verdict"] == "deny" || valueMap["verdict"] ~ /^allow/ ) && ( wantTo == "" || valueMap["address-to"] == wantTo ) ) ;
	resolvedEpoch = valueMap["resolved-epoch"] + 0 ;
	if ( takenFlag && ( resolvedEpoch > bestEpoch + 0 || ( resolvedEpoch == bestEpoch + 0 && valueMap["verdict"] == "deny" ) ) ) {
		recordId = FILENAME ; sub( /^.*\//, "", recordId ) ; sub( /\.md$/, "", recordId ) ;
		printf "%s\tEARLIER-RECORD %s | %s | %s | %s\n", resolvedEpoch, recordId, valueMap["verdict"], valueMap["answered-by"], valueMap["resolved-at"] ;
	} else if ( bestLine != "" ) { printf "%s\t%s\n", bestEpoch, bestLine ; }
} ;
