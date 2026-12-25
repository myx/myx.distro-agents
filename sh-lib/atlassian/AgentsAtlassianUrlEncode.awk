#!/usr/bin/env awk

# Takes -v valueText. Gives it percent-encoded byte for byte: the letters, digits and `._~-` stay, every other byte becomes `%XX`.
BEGIN {
	for ( charIndex = 0 ; charIndex < 256 ; charIndex++ ) { byteOrd[sprintf( "%c", charIndex )] = charIndex ; } ;
	outText = "" ;
	for ( charIndex = 1 ; charIndex <= length( valueText ) ; charIndex++ ) {
		charText = substr( valueText, charIndex, 1 ) ;
		if ( charText ~ /^[A-Za-z0-9._~-]$/ ) { outText = outText charText ; } else { outText = outText sprintf( "%%%02X", byteOrd[charText] ) ; } ;
	} ;
	printf "%s", outText ;
}
