#!/usr/bin/env awk

# Takes -v sinceStamp, the environment feedMembers (`<session> <member>` a line) and session feed.posting files. Gives `<session><TAB><member or -><TAB><line>`
# for each feed line stamped at or after sinceStamp.
BEGIN { rosterCount = split( ENVIRON["feedMembers"], rosterLine, "\n" ) ; for ( rosterAt = 1 ; rosterAt <= rosterCount ; rosterAt++ ) { split( rosterLine[rosterAt], rosterPair, " " ) ; memberOf[rosterPair[1]] = rosterPair[2] ; } ; }
FNR == 1 { feedSession = FILENAME ; sub( /\/feed\.posting$/, "", feedSession ) ; sub( /.*\//, "", feedSession ) ; }
/^20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9:]+Z / && $1 >= sinceStamp { print feedSession "\t" ( feedSession in memberOf ? memberOf[feedSession] : "-" ) "\t" $0 ; }
