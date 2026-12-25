#!/usr/bin/env awk
# Takes the team's own addresses, a line each, and -v wantText.
# Gives exit 0 where one line equals wantText, case and the blanks at either end ignored, else exit 1.
function trimText( textValue ) { sub( /^[ \t\r]+/, "", textValue ) ; sub( /[ \t\r]+$/, "", textValue ) ; return tolower( textValue ) ; }
{ ownText = trimText( $0 ) ; if ( ownText != "" && ownText == trimText( wantText ) ) { foundFlag = 1 ; exit ; } ; }
END { exit foundFlag ? 0 : 1 ; }
