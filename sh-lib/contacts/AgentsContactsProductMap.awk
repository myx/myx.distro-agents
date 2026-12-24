## AgentsContactsProductMap.awk -- the product map of the team data, the one place that knows which products there are and what hangs on them. Takes two inputs that are no files of the store, then the cache of product cards, the
## product records and the person records, as many as given: the rows `<project id> <product id>` of the workspace (two words a line), and its project ids (one word a line). Each record is read from its front matter, the lines
## between the first two `---` lines. A file named `products-cards.tsv` (the cache of product cards: `<id> <title> <page id> <modified> <url>`, a TAB between) may come before the records: a card names a product too.
## A product is known from a record of its own, from a project that names it (`Declares: magic-team:product:<id>`), from a contact that holds a tier for it (`scope-tiers: <id>=<tier>,...`) and from a card.
## Gives the store row `store products present <count> <count of those no record has>`, then `noproduct <count of projects that name no product>`, then a row a product, by id:
## `product <id> <name> <summary> <Confluence keys> <Jira keys> <projects, comma separated> <recorded|unrecorded> <access, comma separated, <contact id>=<tier>> <card page id>`, `-` for none.
## A product with no record has the title of its card for its name, or its id where it has no card. With `-v mapMode=yes` the rows of the map follow, a row for each pair, by product: `projprod <project id> <product id>`
## and `prodcontact <product id> <contact id> <tier>`.
function flushRecord(   entryCount, entryList, entryAt, scopeWord ) {
	if ( isPersonFile ) {
		if ( personId != "" ) {
			entryCount = split( personScopes, entryList, "," ) ;
			for ( entryAt = 1 ; entryAt <= entryCount ; entryAt++ ) {
				if ( entryList[ entryAt ] == "" || index( entryList[ entryAt ], "=" ) < 2 ) continue ;
				scopeWord = substr( entryList[ entryAt ], 1, index( entryList[ entryAt ], "=" ) - 1 ) ;
				accessOf[ scopeWord ] = accessOf[ scopeWord ] ( accessOf[ scopeWord ] == "" ? "" : "," ) personId "=" substr( entryList[ entryAt ], index( entryList[ entryAt ], "=" ) + 1 ) ;
				knownSet[ scopeWord ] = 1 ;
			}
		}
	} else if ( recordId != "" ) { nameOfId[ recordId ] = ( recordName != "" ? recordName : recordId ) ; summaryOfId[ recordId ] = ( recordSummary != "" ? recordSummary : "-" ) ; confluenceOfId[ recordId ] = ( recordConfluence != "" ? recordConfluence : "-" ) ; jiraOfId[ recordId ] = ( recordJira != "" ? recordJira : "-" ) ; recordedSet[ recordId ] = 1 ; }
	recordId = "" ; recordName = "" ; recordSummary = "" ; recordConfluence = "" ; recordJira = "" ; personId = "" ; personScopes = "" ;
}
FILENAME ~ /^\/dev\/fd\// {
	if ( NF >= 2 ) { projectsOf[ $2 ] = projectsOf[ $2 ] ( projectsOf[ $2 ] == "" ? "" : "," ) $1 ; inProductSet[ $1 ] = 1 ; knownSet[ $2 ] = 1 ; }
	else if ( NF == 1 ) { allProjectSet[ $1 ] = 1 ; }
	next ;
}
FILENAME ~ /\/products-cards\.tsv$/ {
	split( $0, cardField, "\t" ) ;
	if ( cardField[ 1 ] != "" ) { cardTitle[ cardField[ 1 ] ] = cardField[ 2 ] ; cardPage[ cardField[ 1 ] ] = ( cardField[ 3 ] != "" ? cardField[ 3 ] : "-" ) ; knownSet[ cardField[ 1 ] ] = 1 ; }
	next ;
}
FNR == 1 { flushRecord() ; frontCount = 0 ; isPersonFile = ( FILENAME ~ /\/persons\/[^\/]*$/ ) ; }
$0 == "---" { frontCount++ ; next ; }
frontCount != 1 { next ; }
{ gsub( /\t/, " " ) ; }
/^product-id: / { recordId = substr( $0, 13 ) ; }
/^name: / { recordName = substr( $0, 7 ) ; }
/^summary: / { recordSummary = substr( $0, 10 ) ; }
/^confluence-space-key: / { recordConfluence = substr( $0, 23 ) ; }
/^jira-project-key: / { recordJira = substr( $0, 19 ) ; }
/^contact-id: / { personId = substr( $0, 13 ) ; }
/^scope-tiers: / { personScopes = substr( $0, 14 ) ; }
END {
	flushRecord() ;
	for ( idKey in recordedSet ) idList[ ++idCount ] = idKey ;
	for ( idKey in knownSet ) if ( ! ( idKey in recordedSet ) ) { idList[ ++idCount ] = idKey ; unrecordedCount++ ; }
	for ( idAt = 2 ; idAt <= idCount ; idAt++ ) { heldId = idList[ idAt ] ; backAt = idAt - 1 ; while ( backAt >= 1 && idList[ backAt ] > heldId ) { idList[ backAt + 1 ] = idList[ backAt ] ; backAt-- ; } idList[ backAt + 1 ] = heldId ; }
	for ( projectName in allProjectSet ) if ( ! ( projectName in inProductSet ) ) noProductCount++ ;
	printf "store\tproducts\tpresent\t%d\t%d\n", idCount + 0, unrecordedCount + 0 ;
	printf "noproduct\t%d\n", noProductCount + 0 ;
	for ( idAt = 1 ; idAt <= idCount ; idAt++ ) {
		idKey = idList[ idAt ] ;
		if ( idKey in recordedSet ) printf "product\t%s\t%s\t%s\t%s\t%s\t%s\trecorded\t%s\t%s\n", idKey, nameOfId[ idKey ], summaryOfId[ idKey ], confluenceOfId[ idKey ], jiraOfId[ idKey ], ( idKey in projectsOf ? projectsOf[ idKey ] : "-" ), ( idKey in accessOf ? accessOf[ idKey ] : "-" ), ( idKey in cardPage ? cardPage[ idKey ] : "-" ) ;
		else printf "product\t%s\t%s\t-\t-\t-\t%s\tunrecorded\t%s\t%s\n", idKey, ( idKey in cardTitle ? cardTitle[ idKey ] : idKey ), ( idKey in projectsOf ? projectsOf[ idKey ] : "-" ), ( idKey in accessOf ? accessOf[ idKey ] : "-" ), ( idKey in cardPage ? cardPage[ idKey ] : "-" ) ;
	}
	if ( mapMode != "yes" ) exit ;
	for ( idAt = 1 ; idAt <= idCount ; idAt++ ) {
		idKey = idList[ idAt ] ;
		pairCount = split( ( idKey in projectsOf ? projectsOf[ idKey ] : "" ), pairList, "," ) ;
		for ( pairAt = 1 ; pairAt <= pairCount ; pairAt++ ) if ( pairList[ pairAt ] != "" ) printf "projprod\t%s\t%s\n", pairList[ pairAt ], idKey ;
	}
	for ( idAt = 1 ; idAt <= idCount ; idAt++ ) {
		idKey = idList[ idAt ] ;
		pairCount = split( ( idKey in accessOf ? accessOf[ idKey ] : "" ), pairList, "," ) ;
		for ( pairAt = 1 ; pairAt <= pairCount ; pairAt++ ) if ( index( pairList[ pairAt ], "=" ) > 1 ) printf "prodcontact\t%s\t%s\t%s\n", idKey, substr( pairList[ pairAt ], 1, index( pairList[ pairAt ], "=" ) - 1 ), substr( pairList[ pairAt ], index( pairList[ pairAt ], "=" ) + 1 ) ;
	}
}
