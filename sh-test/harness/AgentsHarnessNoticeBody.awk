#!/usr/bin/env awk
## Takes the chat index and then the chat file of one session, and `chatWhere` and `wantNum`.
## Prints the body of the `wantNum`-th notice block on that channel as one line, and no-body where it has none.
FILENAME == ARGV[1] { if ( $3 == chatWhere && $4 == "notice" ) { noticeSeen++ ; if ( noticeSeen == wantNum ) { headLine = $5 ; foundNotice = 1 ; } ; } next ; }
foundNotice && FNR >= headLine { if ( FNR == headLine ) { bodyText = "" ; next ; } if ( $0 ~ /^[ \t]*$/ ) { if ( bodyText != "" ) { exit ; } next ; } bodyText = ( bodyText == "" ) ? $0 : bodyText " " $0 ; }
END { print ( bodyText == "" ) ? "no-body" : bodyText ; }
