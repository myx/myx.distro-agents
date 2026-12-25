#!/usr/bin/env awk
## Takes -v checkName and one shell file.
## Prints `<calls> <armings> <definitions> <comments> <mentions>` for the lines naming checkName: the definition, an arming `type` line, a comment, or else a call site.
{
	if ( index( $0, checkName ) == 0 ) { next ; } ;
	mentionCount++ ;
	if ( $0 ~ ( "^[ \t]*" checkName "\\(\\)\\{" ) ) { defCount++ ; next ; } ;
	if ( $0 ~ ( "^[ \t]*type " checkName " > /dev/null" ) ) { armCount++ ; next ; } ;
	if ( $0 ~ /^[ \t]*#/ ) { commentCount++ ; next ; } ;
	callCount++ ;
}
END { printf "%d %d %d %d %d\n", callCount + 0, armCount + 0, defCount + 0, commentCount + 0, mentionCount + 0 ; }
