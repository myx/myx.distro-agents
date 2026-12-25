## Takes project.inf; gives the tools named by its `magic-team:permissions:workspace:*:allow-tool:*:<tool>` rows, as one line
## of words with a space before the first and after the last; nothing where no row names one.
/^[[:space:]]*#/ { next ; }
{
	for ( fieldAt = 1 ; fieldAt <= NF ; ++fieldAt ) {
		if ( index( $fieldAt, "magic-team:permissions:workspace:*:allow-tool:*:" ) == 1 ) {
			fieldCount = split( $fieldAt, floorField, ":" ) ;
			floorList = floorList " " floorField[fieldCount] ;
		}
	}
}
END { if ( floorList != "" ) { print floorList " " ; } ; }
