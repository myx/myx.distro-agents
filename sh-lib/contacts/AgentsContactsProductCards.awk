## The product cards of a Confluence search. Takes the TAB rows of `--confluence-page-search` (CONTENT_ID, TYPE, TITLE, LAST_MODIFIED, URL; the header row is no row);
## prints a row a page, `<id> <title> <page id> <modified> <url>`, the id made from the title: lowercase, a run of other characters one hyphen, none at either end, at most 64 characters.
## A row of another type, a title that makes no id, and a second page of an id (the first is kept) give no row.
BEGIN { FS = "\t" ; OFS = "\t" ; }
function cardId( titleText,   madeId ) {
	madeId = tolower( titleText ) ;
	gsub( /[^a-z0-9]+/, "-", madeId ) ;
	sub( /^-/, "", madeId ) ;
	if ( length( madeId ) > 64 ) madeId = substr( madeId, 1, 64 ) ;
	sub( /-$/, "", madeId ) ;
	return madeId ;
}
$2 == "page" && $1 ~ /^[0-9]+$/ {
	cardKey = cardId( $3 ) ;
	if ( cardKey == "" || cardKey in cardSeen ) next ;
	cardSeen[ cardKey ] = 1 ;
	print cardKey, $3, $1, $4, $5 ;
}
