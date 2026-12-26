#!/usr/bin/env awk

# Takes ask records, reads the front matter of each. Prints the path of each record a wait keeps: `status: reply-pending` with no `follow-floor:`, or `reply-received` with one.
function askEnd() {
	if ( askFile != "" && ( askStatus askFollow == "reply-pending" || askStatus askFollow == "reply-received+follow" ) ) print askFile ;
}
FNR == 1 { askEnd() ; askFile = FILENAME ; askStatus = askFollow = "" ; askBody = 0 ; }
FNR > 1 && $0 == "---" { askBody = 1 ; }
askBody { next ; }
index( $0, "status: " ) == 1 { askStatus = substr( $0, 9 ) ; }
index( $0, "follow-floor: " ) == 1 && length( $0 ) > 14 { askFollow = "+follow" ; }
END { askEnd() ; }
