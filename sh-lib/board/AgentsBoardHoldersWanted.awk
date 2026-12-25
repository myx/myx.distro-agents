#!/usr/bin/env awk

# Takes -F TAB, -v memberList (names separated by blanks), -v sessionId and rows `<member><TAB><spawn id><TAB><session id>`. Gives the rows of those members, and where sessionId is set only those of that session or run.
BEGIN { partCount = split( memberList, partList, " " ) ; for ( partAt = 1 ; partAt <= partCount ; partAt++ ) { oneName = partList[partAt] ; if ( oneName != "" ) { wantSet[oneName] = 1 ; } ; } ; }
( $1 in wantSet ) && ( sessionId == "" || $3 == sessionId || $2 == sessionId ) { print ; }
