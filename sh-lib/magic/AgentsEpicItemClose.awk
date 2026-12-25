## Takes an epic file, with -v spanFirst and -v spanLast (the lines of the item to close, its nested lines with it) and the line for `## Done` in the environment EPIC_LINE (never -v, which decodes a backslash in it);
## gives the epic without those lines, the blank line the item leaves behind kept only where none stands, and the line last under `## Done`, which is added at the end where the epic has none.
function emit(lineIn) { print lineIn ; lastBlank = ( lineIn ~ /^[ \t]*$/ ) ; }
BEGIN { line = ENVIRON["EPIC_LINE"] ; seenDone = 0 ; lastBlank = 0 ; heldBlank = 0 ; }
{
	if ( $0 == "## Done" ) { seenDone = 1 ; }
	if ( NR >= spanFirst && NR <= spanLast ) { next ; }
	## The blank line the closed item leaves behind goes only where one does not already stand.
	if ( NR == spanLast + 1 && $0 ~ /^[ \t]*$/ ) { heldBlank = 1 ; next ; }
	if ( heldBlank && ! lastBlank ) { emit( "" ) ; }
	heldBlank = 0
	emit( $0 )
}
END { if ( ! seenDone ) { emit( "" ) ; emit( "## Done" ) ; } ; emit( line ) ; }
