#!/usr/bin/env awk

# Takes -v floorTs, the functions of AgentsWaitSlackStampFunctions.awk and a rendering of messages (`<ts> | ...` heads, each with its lines). Gives each message whose ts is strictly after floorTs, and the lines of it.
/^[0-9]+\.[0-9]+ \| / { keepLine = ( secOf( $1 ) > secOf( floorTs ) || ( secOf( $1 ) == secOf( floorTs ) && fracOf( $1 ) > fracOf( floorTs ) ) ) ; }
keepLine { print ; }
