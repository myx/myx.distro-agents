#!/usr/bin/env awk
## Takes the trace words of one pseudo-terminal run of the manager screen on one line.
## Prints one line: how the mouse and the other screen stood when the child came up, how often the screen wrote either while it ran, what came after its end, and how they stood at the very end.
{
	for ( fieldNo = 1 ; fieldNo <= NF ; fieldNo++ ) {
		if ( $fieldNo == "up" ) { phaseNo = 1 ; beforeText = mouseState "/" otherState ; continue ; }
		if ( $fieldNo == "end" ) { phaseNo = 2 ; continue ; }
		if ( $fieldNo == "on" || $fieldNo == "off" ) { mouseState = $fieldNo ; if ( phaseNo == 1 ) { duringCount++ ; } if ( phaseNo == 2 && $fieldNo == "on" ) { afterOnSeen = 1 ; } ; }
		if ( $fieldNo == "in" || $fieldNo == "out" ) { otherState = $fieldNo ; if ( phaseNo == 1 ) { duringCount++ ; } if ( phaseNo == 2 && $fieldNo == "in" ) { afterInSeen = 1 ; } ; }
		if ( phaseNo == 2 && afterInSeen && ( $fieldNo == "said" || $fieldNo == "wide" || $fieldNo == "narrow" ) ) { afterText = afterText " " $fieldNo ; }
	}
	print "up at " beforeText ", " duringCount + 0 " while it ran, then" ( afterInSeen ? " in" : "" ) ( afterOnSeen ? " on" : "" ) afterText ", at the end " mouseState "/" otherState ;
}
