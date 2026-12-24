## The two tables of a product card, from a Confluence page in storage format. Takes the page on stdin, in any line shape.
## Prints a row for each table row under the heading "Repositories" (`CARD-REPOSITORY: <repository>	<what it holds>`) and under the heading "Whom to ask" (`CARD-ASK: <question>	<whom to ask>`), in page order.
## A header row (`<th>`), a table under another heading and text outside a table give no row. Tags are cut and the entities &nbsp; &lt; &gt; &quot; &#39; &amp; are read. Where a row has one cell, the second is `-`.
## Ends 1 at the end where the page had neither heading, so the caller can say it is no card.
function plain( cell ) {
	gsub( /<[^>]*>/, "", cell ) ;
	gsub( /&nbsp;/, " ", cell ) ;
	gsub( /&lt;/, "<", cell ) ;
	gsub( /&gt;/, ">", cell ) ;
	gsub( /&quot;/, "\"", cell ) ;
	gsub( /&#39;/, "'", cell ) ;
	gsub( /&amp;/, "\\&", cell ) ;
	gsub( /[ \t\r]+/, " ", cell ) ;
	sub( /^ /, "", cell ) ;
	sub( / $/, "", cell ) ;
	return cell ;
}
BEGIN { FS = "\n" ; RS = "\001" ; section = "" ; seen = 0 ; }
{
	page = $0 ;
	gsub( /\r/, "", page ) ;
	gsub( /<h[1-6][ >]/, "\n&", page ) ;
	gsub( /<tr[ >]/, "\n&", page ) ;
	rows = split( page, line, "\n" ) ;
	for ( at = 1 ; at <= rows ; at++ ) {
		one = line[ at ] ;
		if ( one ~ /^<h[1-6][ >]/ ) {
			sub( /<\/h[1-6]>.*$/, "", one ) ;
			section = plain( one ) ;
			if ( section == "Repositories" || section == "Whom to ask" ) seen = 1 ;
			continue ;
		}
		if ( one !~ /^<tr[ >]/ ) continue ;
		if ( section != "Repositories" && section != "Whom to ask" ) continue ;
		if ( one ~ /<th[ >]/ ) continue ;
		sub( /<\/tr>.*$/, "", one ) ;
		gsub( /<\/td>/, "\001", one ) ;
		cells = split( one, cell, "\001" ) ;
		first = plain( cell[ 1 ] ) ;
		second = cells >= 2 ? plain( cell[ 2 ] ) : "" ;
		if ( first == "" ) continue ;
		if ( second == "" ) second = "-" ;
		printf "%s\t%s\n", ( section == "Repositories" ? "CARD-REPOSITORY: " : "CARD-ASK: " ) first, second ;
	}
}
END { exit seen ? 0 : 1 ; }
