#!/usr/bin/env awk
## Takes two files of the output of the shell's `times`, the one taken before and the one taken after. Prints the whole seconds of processor time between them.
function secondsOf( timeText,   timeParts ) { split( timeText, timeParts, /[ms]/ ) ; return timeParts[1] * 60 + timeParts[2] ; }
FNR == 2 { cpuTotal[ FILENAME ] = secondsOf( $1 ) + secondsOf( $2 ) ; }
END { print int( cpuTotal[ ARGV[ 2 ] ] - cpuTotal[ ARGV[ 1 ] ] ) ; }
