#!/usr/bin/env awk
## Takes -F tab, -v ownerFile, -v ownerRel (its path below the package), -v defineFile (rows `<function><TAB><include>`), -v gapFile, and the owner file as input.
## Appends to gapFile a row `<ownerRel><TAB><function><TAB><include>` for each function the owner file calls whose include it does not name.
BEGIN {
	while ( ( getline lineBuf < defineFile ) > 0 ) {
		split( lineBuf, partList, "\t" ) ;
		if ( partList[1] != "" ) {
			if ( partList[1] in ownerMap ) { ownerMap[partList[1]] = "AMBIGUOUS" ; }
			else { ownerMap[partList[1]] = partList[2] ; } ;
		} ;
	} ;
}
{ wholeText = wholeText "\n" $0 ; }
END {
	while ( ( getline lineBuf < ownerFile ) > 0 ) {
		if ( lineBuf ~ /^[ \t]*#/ ) { continue ; } ;
		while ( match( lineBuf, /[A-Za-z_][A-Za-z0-9_]*/ ) ) {
			wordName = substr( lineBuf, RSTART, RLENGTH ) ;
			wordBefore = ( RSTART > 1 ) ? substr( lineBuf, RSTART - 1, 1 ) : "" ;
			wordAfter = substr( lineBuf, RSTART + RLENGTH, 2 ) ;
			lineBuf = substr( lineBuf, RSTART + RLENGTH ) ;
			if ( wordBefore == "/" || wordBefore == "." || wordAfter ~ /^\.[A-Za-z]/ ) { continue ; } ;
			if ( !( wordName in ownerMap ) ) { continue ; } ;
			if ( ownerMap[wordName] == "AMBIGUOUS" || ownerMap[wordName] == ownerRel ) { continue ; } ;
			if ( index( wholeText, ownerMap[wordName] ) == 0 ) { print ownerRel "\t" wordName "\t" ownerMap[wordName] >> gapFile ; } ;
		} ;
	} ;
}
