#!/usr/bin/env awk

# Takes a thread verdict's output, with -F'\t'. Prints the newest ts of its ANSWER-TS and CLARIFY lines.

function isNewer( leftTs, rightTs,    leftSecond, rightSecond, leftFraction, rightFraction ) {
	leftSecond = leftTs ; sub( /\..*$/, "", leftSecond ) ; rightSecond = rightTs ; sub( /\..*$/, "", rightSecond ) ;
	leftFraction = leftTs ; sub( /^[^.]*\.?/, "", leftFraction ) ; rightFraction = rightTs ; sub( /^[^.]*\.?/, "", rightFraction ) ;
	return ( leftSecond + 0 > rightSecond + 0 || ( leftSecond + 0 == rightSecond + 0 && substr( leftFraction "000000", 1, 6 ) > substr( rightFraction "000000", 1, 6 ) ) ) ;
}

$1 == "ANSWER-TS" || $1 == "CLARIFY" { if ( topTs == "" || isNewer( $2, topTs ) ) { topTs = $2 ; } ; }

END { print topTs ; }
