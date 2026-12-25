#!/usr/bin/env awk
# Takes the answers AgentsSlackThreadAnswers.awk printed for one question and -v sinceTs=<ts>.
# Gives the lines ahead of the first reply and every reply whose head "<ts> | <user> | <text>" is newer than sinceTs, with the lines under it.
# A line under a head goes with its reply whatever it starts with. A ts compares as seconds and a fixed-width fraction, never a float.

function secOf( stampText ) { sub( /\..*$/, "", stampText ) ; return ( stampText == "" ? 0 : stampText + 0 ) ; }
function fracOf( stampText ) { if ( stampText !~ /\./ ) { return "000000" ; } sub( /^[^.]*\./, "", stampText ) ; return substr( stampText "000000", 1, 6 ) ; }
function newerThan( leftStamp, rightStamp ) {
	if ( secOf( leftStamp ) != secOf( rightStamp ) ) { return secOf( leftStamp ) > secOf( rightStamp ) ; }
	return fracOf( leftStamp ) > fracOf( rightStamp ) ;
}

BEGIN { keepReply = 1 ; }

## A head says by its own ts whether its reply is kept.
{
	headLine = $0 ;
	if ( headLine ~ /^[0-9]+\.[0-9]+ \| / ) {
		sub( / .*$/, "", headLine ) ;
		keepReply = ( sinceTs == "" || newerThan( headLine, sinceTs ) ) ;
	}
}
keepReply { print ; }
