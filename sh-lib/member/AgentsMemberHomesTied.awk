#!/usr/bin/env awk

# Takes -F TAB and the candidate rows `<workspace><TAB><link kind><TAB><folder>` of one member. Gives the workspace of each row still tied after the first rule, a line each, where more than one is, else nothing. A row of an installed copy beats a source-declared one.
NF >= 3 { rowCount++ ; workspaceMap[rowCount] = $1 ; kindMap[rowCount] = $2 ; if ( $2 != "source-declared" ) { installedFlag++ ; } ; }
END {
	for ( rowIndex = 1 ; rowIndex <= rowCount ; rowIndex++ ) { if ( ! installedFlag || kindMap[rowIndex] != "source-declared" ) { tiedCount++ ; outText = outText workspaceMap[rowIndex] "\n" ; } ; } ;
	if ( tiedCount > 1 ) { printf "%s", outText ; } ;
}
