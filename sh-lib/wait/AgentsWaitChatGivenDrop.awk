#!/usr/bin/env awk

# Takes -v givenFile (lines `<conversation>:<ts>` the session chat handed over), -v convId (the conversation before any heading) and the rendering of a Slack source. Gives the rendering without the messages in givenFile, and exit 3 where no message is left.
BEGIN { while ( ( getline givenLine < givenFile ) > 0 ) { givenSeen[givenLine] = 1 ; } ; }
function convOf( nameWord ) { sub( /:.*$/, "", nameWord ) ; return ( nameWord ~ /^[CDG][A-Z0-9]+$/ ) ? nameWord : convId ; }
/^# in / || /^# via slack:/ { convId = convOf( $3 ) ; dropLine = 0 ; print ; next ; }
/^# / { dropLine = 0 ; print ; next ; }
/^[0-9]+\.[0-9]+ \| / { dropLine = ( ( convId ":" $1 ) in givenSeen ) ; if ( ! dropLine ) { keptCount++ ; } ; }
! dropLine { print ; }
END { exit ( keptCount > 0 ? 0 : 3 ) ; }
