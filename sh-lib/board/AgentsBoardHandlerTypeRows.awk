#!/usr/bin/env awk

# Takes the routine file magic-team.advance.routine. Gives `<type><TAB><routine file name, or -><TAB><gate>` for each row of its table `Next iteration by document type`.
/^# / { inSection = ( $0 == "# Next iteration by document type" ) ; next ; }
inSection && /^\|/ {
	cellCount = split( $0, cellList, "|" ) ;
	for ( cellIndex = 1 ; cellIndex <= cellCount ; cellIndex++ ) { gsub( /^[ \t]+|[ \t]+$/, "", cellList[cellIndex] ) ; } ;
	if ( cellList[2] == "type" || cellList[2] ~ /^-+$/ || cellList[2] == "" ) { next ; }
	routineName = cellList[3] ;
	if ( routineName != "-" && routineName !~ /[.]md$/ ) { routineName = routineName ".md" ; }
	printf "%s\t%s\t%s\n", cellList[2], routineName, cellList[4] ;
}
