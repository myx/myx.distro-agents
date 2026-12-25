#!/usr/bin/env awk

# Takes the environment variable CHECKLIST_FRAME_MAP, a line each `<routine file><TAB><list path>`, and the list files. Gives the open and in-progress items of each file, a line each, led by the routine file its path was mapped to.
BEGIN {
	mapCount = split( ENVIRON["CHECKLIST_FRAME_MAP"], mapPart, "\n" ) ;
	for ( mapAt = 1 ; mapAt <= mapCount ; mapAt++ ) {
		tabAt = index( mapPart[mapAt], "\t" ) ;
		if ( tabAt ) { frameOf[substr( mapPart[mapAt], tabAt + 1 )] = substr( mapPart[mapAt], 1, tabAt - 1 ) ; }
	}
}
FNR == 1 { frameName = ( FILENAME in frameOf ) ? frameOf[FILENAME] : "" ; }
/^- \[[ ~]\] / { print frameName ": " $0 ; }
