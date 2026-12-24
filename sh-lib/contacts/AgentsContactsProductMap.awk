## AgentsContactsProductMap.awk -- the product map of the team data, the one place that knows which products there are and what hangs on them. Takes two inputs that are no files of the store, then the cache of product cards, the
## product records and the person records, as many as given: the rows `<project id> <product id>` of the workspace (two words a line), and its project ids (one word a line). Each record is read from its front matter, the lines
## between the first two `---` lines. A file named `products-cards.tsv` (the cache of product cards: `<id> <title> <page id> <modified> <url>`, a TAB between) may come before the records: a card names a product too.
## A product is known from a record of its own, from a project that names it (`Declares: magic-team:product:<id>`), from a contact that holds a tier for it (`scope-tiers: <id>=<tier>,...`) and from a card.
## Gives the store row `store products present <count> <count of those no record has>`, then `noproduct <count of projects that name no product>`, then a row a product, by id:
## `product <id> <name> <summary> <Confluence keys> <Jira keys> <projects, comma separated> <recorded|unrecorded> <access, comma separated, <contact id>=<tier>> <card page id>`, `-` for none.
## A product with no record has the title of its card for its name, or its id where it has no card. With `-v map=yes` the rows of the map follow, a row for each pair, by product: `projprod <project id> <product id>`
## and `prodcontact <product id> <contact id> <tier>`.
function flush() {
	if ( isPerson ) {
		if ( who != "" ) {
			entries = split( scopes, entry, "," ) ;
			for ( at = 1 ; at <= entries ; at++ ) {
				if ( entry[at] == "" || index( entry[at], "=" ) < 2 ) continue ;
				scope = substr( entry[at], 1, index( entry[at], "=" ) - 1 ) ;
				accessOf[scope] = accessOf[scope] ( accessOf[scope] == "" ? "" : "," ) who "=" substr( entry[at], index( entry[at], "=" ) + 1 ) ;
				known[scope] = 1 ;
			}
		}
	} else if ( id != "" ) { named[id] = ( nm != "" ? nm : id ) ; summed[id] = ( sm != "" ? sm : "-" ) ; confluence[id] = ( cf != "" ? cf : "-" ) ; jira[id] = ( jr != "" ? jr : "-" ) ; recorded[id] = 1 ; }
	id = "" ; nm = "" ; sm = "" ; cf = "" ; jr = "" ; who = "" ; scopes = "" ;
}
FILENAME ~ /^\/dev\/fd\// {
	if ( NF >= 2 ) { projectsOf[$2] = projectsOf[$2] ( projectsOf[$2] == "" ? "" : "," ) $1 ; inProduct[$1] = 1 ; known[$2] = 1 ; }
	else if ( NF == 1 ) { allProject[$1] = 1 ; }
	next ;
}
FILENAME ~ /\/products-cards\.tsv$/ {
	split( $0, cardField, "\t" ) ;
	if ( cardField[1] != "" ) { cardTitle[ cardField[1] ] = cardField[2] ; cardPage[ cardField[1] ] = ( cardField[3] != "" ? cardField[3] : "-" ) ; known[ cardField[1] ] = 1 ; }
	next ;
}
FNR == 1 { flush() ; front = 0 ; isPerson = ( FILENAME ~ /\/persons\/[^\/]*$/ ) ; }
$0 == "---" { front++ ; next ; }
front != 1 { next ; }
{ gsub( /\t/, " " ) ; }
/^product-id: / { id = substr( $0, 13 ) ; }
/^name: / { nm = substr( $0, 7 ) ; }
/^summary: / { sm = substr( $0, 10 ) ; }
/^confluence-space-key: / { cf = substr( $0, 23 ) ; }
/^jira-project-key: / { jr = substr( $0, 19 ) ; }
/^contact-id: / { who = substr( $0, 13 ) ; }
/^scope-tiers: / { scopes = substr( $0, 14 ) ; }
END {
	flush() ;
	for ( key in recorded ) ids[++count] = key ;
	for ( key in known ) if ( !( key in recorded ) ) { ids[++count] = key ; unrecordedCount++ ; }
	for ( at = 2 ; at <= count ; at++ ) { held = ids[at] ; back = at - 1 ; while ( back >= 1 && ids[back] > held ) { ids[back + 1] = ids[back] ; back-- ; } ids[back + 1] = held ; }
	for ( project in allProject ) if ( !( project in inProduct ) ) noProductCount++ ;
	printf "store\tproducts\tpresent\t%d\t%d\n", count + 0, unrecordedCount + 0 ;
	printf "noproduct\t%d\n", noProductCount + 0 ;
	for ( at = 1 ; at <= count ; at++ ) {
		key = ids[at] ;
		if ( key in recorded ) printf "product\t%s\t%s\t%s\t%s\t%s\t%s\trecorded\t%s\t%s\n", key, named[key], summed[key], confluence[key], jira[key], ( key in projectsOf ? projectsOf[key] : "-" ), ( key in accessOf ? accessOf[key] : "-" ), ( key in cardPage ? cardPage[key] : "-" ) ;
		else printf "product\t%s\t%s\t-\t-\t-\t%s\tunrecorded\t%s\t%s\n", key, ( key in cardTitle ? cardTitle[key] : key ), ( key in projectsOf ? projectsOf[key] : "-" ), ( key in accessOf ? accessOf[key] : "-" ), ( key in cardPage ? cardPage[key] : "-" ) ;
	}
	if ( map != "yes" ) exit ;
	for ( at = 1 ; at <= count ; at++ ) {
		key = ids[at] ;
		pairs = split( ( key in projectsOf ? projectsOf[key] : "" ), pair, "," ) ;
		for ( one = 1 ; one <= pairs ; one++ ) if ( pair[one] != "" ) printf "projprod\t%s\t%s\n", pair[one], key ;
	}
	for ( at = 1 ; at <= count ; at++ ) {
		key = ids[at] ;
		pairs = split( ( key in accessOf ? accessOf[key] : "" ), pair, "," ) ;
		for ( one = 1 ; one <= pairs ; one++ ) if ( index( pair[one], "=" ) > 1 ) printf "prodcontact\t%s\t%s\t%s\n", key, substr( pair[one], 1, index( pair[one], "=" ) - 1 ), substr( pair[one], index( pair[one], "=" ) + 1 ) ;
	}
}
