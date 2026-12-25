#!/usr/bin/env awk

# Takes -v headingText, the environment SURFACE_LINES and a note. Gives the note with the lines under the heading headingText replaced by SURFACE_LINES, or with the heading and the lines added at its end where it has none.
BEGIN { newText = ENVIRON["SURFACE_LINES"] ; }
$0 == headingText { onSection = 1 ; seenFlag = 1 ; print ; print "" ; if ( newText != "" ) { print newText ; print "" ; } ; next ; }
onSection && /^# / { onSection = 0 ; }
onSection { next ; }
{ print ; }
END { if ( ! seenFlag && newText != "" ) { print "" ; print headingText ; print "" ; print newText ; } ; }
