#!/usr/bin/env awk

# Takes -v floorTs, the functions of AgentsWaitSlackStampFunctions.awk and a rendering of messages with `# in <conversation>` head lines. Gives each message strictly after floorTs, and a `# in` head only in front of a message that is kept.
/^# in / { pendingHead = $0 ; next ; }
/^[0-9]+\.[0-9]+ \| / { keepLine = ( secOf( $1 ) > secOf( floorTs ) || ( secOf( $1 ) == secOf( floorTs ) && fracOf( $1 ) > fracOf( floorTs ) ) ) ; if ( keepLine && pendingHead != "" ) { print pendingHead ; pendingHead = "" ; } ; }
keepLine { print ; }
