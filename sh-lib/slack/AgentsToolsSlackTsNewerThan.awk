#!/usr/bin/env awk
# True when candidateTs is strictly newer than floorTs (both Slack ts values).
function secOf(tsValue) {
	sub(/\..*$/, "", tsValue)
	if ( tsValue == "" ) { tsValue = "0" ; }
	return tsValue + 0
}
function fracOf(tsValue,   fracText) {
	fracText = tsValue
	if ( fracText !~ /\./ ) { return "000000" ; }
	sub(/^[^.]*\./, "", fracText)
	while ( length(fracText) < 6 ) { fracText = fracText "0" ; }
	return substr(fracText, 1, 6)
}
BEGIN {
	candidateSec = secOf(candidateTs)
	floorSec = secOf(floorTs)
	if ( candidateSec > floorSec ) { exit 0 ; }
	if ( candidateSec < floorSec ) { exit 1 ; }
	if ( fracOf(candidateTs) > fracOf(floorTs) ) { exit 0 ; }
	exit 1
}
