#!/usr/bin/env awk

# Takes -v tabChar and the output of `git log --format=@@%ct@@ --name-only`, newest first. Gives `<file name><tabChar><commit epoch>` once for each file name, from the first commit that names it.
/^@@[0-9]+@@$/ { commitTime = substr( $0, 3, length( $0 ) - 4 ) ; next ; }
$0 == "" { next ; }
{
	itemName = $0 ;
	sub( /^.*\//, "", itemName ) ;
	if ( itemName in seenName ) { next ; } ;
	seenName[itemName] = 1 ;
	print itemName tabChar commitTime ;
}
