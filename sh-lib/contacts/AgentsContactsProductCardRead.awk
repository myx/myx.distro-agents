## The data tables of a product card, from a Confluence page in storage format. Takes the page on stdin, in any line shape, and the variable `fieldMap`: one entry for each table read as data, `<heading>=<row label>`, a semicolon
## between (the contract’s `field` column: `Repositories=CARD-REPOSITORY;Whom to ask=CARD-ASK`).
## Prints a row for each body row of a table under such a heading, `<row label>: <first cell>`, a TAB, `<second cell>`, in page order. A header row (`<th>`), a table under another heading and text outside a table give no row.
## Tags are cut and the entities &nbsp; &lt; &gt; &quot; &#39; &amp; are read. Where a row has one cell, the second is `-`. Ends 1 where the page held none of the headings, so the caller can say it is no card.
function plainText( cellText ) {
	gsub( /<[^>]*>/, "", cellText ) ;
	gsub( /&nbsp;/, " ", cellText ) ;
	gsub( /&lt;/, "<", cellText ) ;
	gsub( /&gt;/, ">", cellText ) ;
	gsub( /&quot;/, "\"", cellText ) ;
	gsub( /&#39;/, "'", cellText ) ;
	gsub( /&amp;/, "\\&", cellText ) ;
	gsub( /[ \t\r]+/, " ", cellText ) ;
	sub( /^ /, "", cellText ) ;
	sub( / $/, "", cellText ) ;
	return cellText ;
}
BEGIN {
	RS = "\001" ;
	mapCount = split( fieldMap, mapEntry, ";" ) ;
	for ( mapAt = 1 ; mapAt <= mapCount ; mapAt++ ) rowLabel[ substr( mapEntry[ mapAt ], 1, index( mapEntry[ mapAt ], "=" ) - 1 ) ] = substr( mapEntry[ mapAt ], index( mapEntry[ mapAt ], "=" ) + 1 ) ;
}
{
	pageText = $0 ;
	gsub( /\r/, "", pageText ) ;
	gsub( /<h[1-6][ >]/, "\n&", pageText ) ;
	gsub( /<tr[ >]/, "\n&", pageText ) ;
	lineCount = split( pageText, lineList, "\n" ) ;
	for ( lineAt = 1 ; lineAt <= lineCount ; lineAt++ ) {
		oneLine = lineList[ lineAt ] ;
		if ( oneLine ~ /^<h[1-6][ >]/ ) {
			sub( /<\/h[1-6]>.*$/, "", oneLine ) ;
			sectionName = plainText( oneLine ) ;
			if ( sectionName in rowLabel ) pageHasField = 1 ;
			continue ;
		}
		if ( oneLine !~ /^<tr[ >]/ || ! ( sectionName in rowLabel ) || oneLine ~ /<th[ >]/ ) continue ;
		sub( /<\/tr>.*$/, "", oneLine ) ;
		gsub( /<\/td>/, "\001", oneLine ) ;
		cellCount = split( oneLine, cellList, "\001" ) ;
		firstCell = plainText( cellList[ 1 ] ) ;
		secondCell = cellCount >= 2 ? plainText( cellList[ 2 ] ) : "" ;
		if ( firstCell == "" ) continue ;
		if ( secondCell == "" ) secondCell = "-" ;
		printf "%s: %s\t%s\n", rowLabel[ sectionName ], firstCell, secondCell ;
	}
}
END { exit pageHasField ? 0 : 1 ; }
