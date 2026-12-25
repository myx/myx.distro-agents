#!/usr/bin/env awk
## Takes -v wordText, -v modeName (`exact` or `prefix`) and an include file.
## Exits 0 where a case arm label of the file, outside comments, equals the word (exact) or begins with it (prefix), else 1.
/^[[:space:]]*#/ { next ; }
/^[[:space:]]*--/ {
	labelText = $0 ;
	sub( /^[[:space:]]*/, "", labelText ) ;
	sub( /\).*$/, "", labelText ) ;
	labelParts = split( labelText, partList, "|" ) ;
	for ( partAt = 1 ; partAt <= labelParts ; partAt++ ) {
		if ( modeName == "exact" && partList[partAt] == wordText ) { foundFlag = 1 ; exit ; } ;
		if ( modeName == "prefix" && index( partList[partAt], wordText ) == 1 ) { foundFlag = 1 ; exit ; } ;
	} ;
}
END { exit foundFlag ? 0 : 1 ; }
