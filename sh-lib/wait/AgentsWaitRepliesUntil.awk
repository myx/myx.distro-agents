#!/usr/bin/env awk

# Takes -v channelId, -v afterTs, the functions of AgentsWaitSlackStampFunctions.awk and the lines of the run's own posts, `<channel>:<ts> <ts> ...`. Gives the oldest post ts of that channel that is newer than afterTs, or nothing.
function newerThan( firstTs, otherTs ) { return ( secOf( firstTs ) > secOf( otherTs ) || ( secOf( firstTs ) == secOf( otherTs ) && fracOf( firstTs ) > fracOf( otherTs ) ) ) ; }
{ split( $1, wherePart, ":" ) ; if ( wherePart[1] == channelId && wherePart[2] == $2 && newerThan( $2, afterTs ) && ( bestTs == "" || newerThan( bestTs, $2 ) ) ) { bestTs = $2 ; } ; }
END { print bestTs ; }
