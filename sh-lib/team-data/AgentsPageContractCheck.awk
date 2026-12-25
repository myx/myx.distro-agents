## A page in Confluence storage format against the sections of its contract. Takes the page on stdin or as the file, in any line shape, and the variables `sectionSpec` (the rows of the contract’s `## Sections` table,
## `<heading>|<presence>|<shape>|<columns>|<field>`, a semicolon between, from AgentsPageContractSections.awk) and `shownName` (the name each row carries), both read from the environment. A section is an `<h2>` heading and what follows it up to
## the next `<h2>`. Prints a row `<shownName>:1: <rule>: <text>` for each fault, in the order of the contract: contract-section (a required heading is missing), contract-duplicate (a heading twice), contract-shape (a
## table where the contract wants text, or none where it wants a table), contract-columns (the header cells are not the contract’s, in order, and `*` stands for any cell), contract-row (a body row of a table read
## as data has fewer cells than the header, or an empty first cell). A heading the contract does not name is not checked. Text is not measured. Prints nothing for a page that meets the contract.
function plainText( cellText ) {
	gsub( /<[^>]*>/, "", cellText ) ;
	gsub( /&nbsp;/, " ", cellText ) ;
	gsub( /&lt;/, "<", cellText ) ;
	gsub( /&gt;/, ">", cellText ) ;
	gsub( /&amp;/, "\\&", cellText ) ;
	gsub( /[ \t\r]+/, " ", cellText ) ;
	gsub( /^ | $/, "", cellText ) ;
	return cellText ;
}
function faultRow( ruleName, faultText ) {
	print shownName ":1: " ruleName ": " faultText ;
}
BEGIN {
	RS = "\001" ;
	shownName = ENVIRON[ "shownName" ] ;
	specCount = split( ENVIRON[ "sectionSpec" ], specRow, ";" ) ;
}
{
	pageText = $0 ;
	gsub( /\r/, "", pageText ) ;
	gsub( /<h[1-6][ >]/, "\n&", pageText ) ;
	gsub( /<table[ >]/, "\n&", pageText ) ;
	gsub( /<tr[ >]/, "\n&", pageText ) ;
	lineCount = split( pageText, lineList, "\n" ) ;
	for ( lineAt = 1 ; lineAt <= lineCount ; lineAt++ ) {
		oneLine = lineList[ lineAt ] ;
		if ( oneLine ~ /^<h2[ >]/ ) {
			sub( /<\/h2>.*$/, "", oneLine ) ;
			sectionName = plainText( oneLine ) ;
			seenCount[ sectionName ]++ ;
			continue ;
		}
		if ( sectionName == "" ) continue ;
		if ( oneLine ~ /^<table[ >]/ ) { tableCount[ sectionName ]++ ; continue ; }
		if ( oneLine !~ /^<tr[ >]/ || tableCount[ sectionName ] != 1 ) continue ;
		sub( /<\/tr>.*$/, "", oneLine ) ;
		if ( oneLine ~ /<th[ >]/ ) {
			gsub( /<\/th>/, "\001", oneLine ) ;
			headCount[ sectionName ] = split( oneLine, headCell, "\001" ) - 1 ;
			for ( cellAt = 1 ; cellAt <= headCount[ sectionName ] ; cellAt++ ) headText[ sectionName, cellAt ] = plainText( headCell[ cellAt ] ) ;
			continue ;
		}
		gsub( /<\/td>/, "\001", oneLine ) ;
		bodyCount = split( oneLine, bodyCell, "\001" ) - 1 ;
		if ( bodyCount < headCount[ sectionName ] || plainText( bodyCell[ 1 ] ) == "" ) badRows[ sectionName ]++ ;
	}
}
END {
	for ( specAt = 1 ; specAt <= specCount ; specAt++ ) {
		split( specRow[ specAt ], specCell, "|" ) ;
		headingName = specCell[ 1 ] ; wantShape = specCell[ 3 ] ;
		if ( seenCount[ headingName ] == 0 ) {
			if ( specCell[ 2 ] == "required" ) faultRow( "contract-section", "the required section " headingName " is missing" ) ;
			continue ;
		}
		if ( seenCount[ headingName ] > 1 ) faultRow( "contract-duplicate", "the heading " headingName " stands " seenCount[ headingName ] " times" ) ;
		if ( wantShape == "text" && tableCount[ headingName ] > 0 ) faultRow( "contract-shape", "the section " headingName " is text and holds a table" ) ;
		if ( wantShape != "table" ) continue ;
		if ( tableCount[ headingName ] == 0 ) { faultRow( "contract-shape", "the section " headingName " is a table and holds none" ) ; continue ; }
		wantCount = split( specCell[ 4 ], wantCell, ", " ) ;
		columnsOk = ( wantCount == headCount[ headingName ] ) ;
		for ( cellAt = 1 ; columnsOk && cellAt <= wantCount ; cellAt++ ) if ( wantCell[ cellAt ] != "*" && wantCell[ cellAt ] != headText[ headingName, cellAt ] ) columnsOk = 0 ;
		if ( ! columnsOk ) faultRow( "contract-columns", "the table of " headingName " has other header cells than: " specCell[ 4 ] ) ;
		if ( specCell[ 5 ] != "-" && badRows[ headingName ] > 0 ) faultRow( "contract-row", "the table of " headingName " has " badRows[ headingName ] " row(s) with fewer cells than its header or an empty first cell" ) ;
	}
}
