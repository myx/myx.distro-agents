#!/usr/bin/env awk
## Takes the harness text.
## Prints each `--operation` word that the functions of the harness pass to DistroAgentsTools, one a line.
/^AgentsHarness[A-Za-z]*\(\) *\{/ { insideFn = 1 ; next ; }
/^}/ { insideFn = 0 ; next ; }
insideFn && /DistroAgentsTools(\.fn\.sh"?)? +--/ {
	lineText = $0 ;
	while ( match( lineText, /DistroAgentsTools(\.fn\.sh"?)? +--[a-z][a-z0-9-]+/ ) ) {
		wordText = substr( lineText, RSTART, RLENGTH ) ; sub( /.* /, "", wordText ) ; print wordText ;
		lineText = substr( lineText, RSTART + RLENGTH ) ;
	}
}
