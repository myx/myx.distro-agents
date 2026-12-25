#!/usr/bin/env awk

# Takes rows `<index><TAB><state><TAB><item path>`. Gives `<stamp key><TAB><index><TAB><state><TAB><path>`, the key the UTC stamp in the item's file name (`<type>-<stamp>-...`), and `~` where the name holds none.
{
	itemName = $3 ;
	sub( /^.*\//, "", itemName ) ;
	stampKey = itemName ;
	sub( /^[^-]*-/, "", stampKey ) ;
	sub( /-.*$/, "", stampKey ) ;
	if ( stampKey !~ /^[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T/ ) { stampKey = "~" ; }
	printf( "%s\t%s\t%s\t%s\n", stampKey, $1, $2, $3 ) ;
}
