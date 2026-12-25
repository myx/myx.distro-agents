#!/usr/bin/env awk
## Takes -v checkName, -v gateName (the main function of the file that defines checkName) and one shell file.
## Prints `<calls> <armings> <definitions> <comments> <mentions>` for the lines naming checkName or arming gateName: the definition, an arming `type` line, a comment, or else a call site.
{
	armLine = ( $0 ~ ( "^[ \t]*type " gateName " > /dev/null" ) ) ;
	if ( index( $0, checkName ) == 0 && ! armLine ) { next ; } ;
	mentionCount++ ;
	if ( $0 ~ ( "^[ \t]*" checkName "\\(\\)\\{" ) ) { defCount++ ; next ; } ;
	if ( armLine ) { armCount++ ; next ; } ;
	if ( $0 ~ /^[ \t]*#/ ) { commentCount++ ; next ; } ;
	callCount++ ;
}
END { printf "%d %d %d %d %d\n", callCount + 0, armCount + 0, defCount + 0, commentCount + 0, mentionCount + 0 ; }
