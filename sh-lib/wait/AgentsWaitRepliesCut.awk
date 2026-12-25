#!/usr/bin/env awk

# Takes -v untilTs, the functions of AgentsWaitSlackStampFunctions.awk and the rendering of a conversation. Gives its first line, a `## target=` line, and every message line older than untilTs with the lines under it.
/^[0-9]+\.[0-9]+ \| / { keepLine = ( secOf( untilTs ) > secOf( $1 ) || ( secOf( untilTs ) == secOf( $1 ) && fracOf( untilTs ) > fracOf( $1 ) ) ) ; }
NR == 1 && /^## target=/ { print ; next ; }
keepLine || NR == 1 { print ; }
