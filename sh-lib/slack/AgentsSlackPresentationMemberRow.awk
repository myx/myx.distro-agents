#!/usr/bin/env awk
# Takes one team-members-names registry as a file and -v memberName.
# Gives the row of that member as `<mark> TAB <first> TAB <family> TAB <alias>`, an absent value empty, and exit 1 for no row.
$1 == memberName {
	for ( fieldIndex = 2 ; fieldIndex <= 5 ; fieldIndex++ ) { if ( $fieldIndex == "-" ) { $fieldIndex = "" ; } ; }
	gsub( /_/, " ", $3 ) ;
	gsub( /_/, " ", $4 ) ;
	printf "%s\t%s\t%s\t%s\n", $2, $3, $4, $5 ;
	foundFlag = 1 ;
	exit ;
}
END { exit foundFlag ? 0 : 1 ; }
