#!/usr/bin/env awk

# Takes Decisions lines, with -v wantText. Prints the first answer line, struck ones aside, that holds the text; rc 1 when none.

! lineFound && / (answer|verdict|resolved|clarification): / && ! index( $0, "[struck by " ) {
	normLine = tolower( $0 ) ; gsub( /[^a-z0-9]+/, " ", normLine ) ; sub( /^ /, "", normLine ) ; sub( / $/, "", normLine ) ;
	if ( index( " " normLine " ", wantText ) ) { print ; lineFound = 1 ; }
}
END { exit ( lineFound ? 0 : 1 ) ; }
