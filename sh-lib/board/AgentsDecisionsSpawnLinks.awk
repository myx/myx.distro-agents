#!/usr/bin/env awk

# Takes spawn records, with -v who and item. rc 0 where a record owned by who names the item in `spawns:` or `spawned-by:`.

FNR == 1 { fenceCount = 0 ; ownerName = "" ; itemLinked = 0 ; }
$0 == "---" { if ( ++fenceCount == 2 && ownerName == wantOwner && itemLinked ) { ownFound = 1 ; exit ; } next ; }
fenceCount == 1 && index( $0, "owner: " ) == 1 { ownerName = substr( $0, 8 ) ; }
fenceCount == 1 && ( index( $0, "spawns: " ) == 1 || index( $0, "spawned-by: " ) == 1 ) {
	linkText = $0 ; sub( /^[a-z-]+: /, "", linkText ) ; gsub( / /, "", linkText ) ;
	partTotal = split( linkText, partList, "," ) ;
	for ( partAt = 1 ; partAt <= partTotal ; partAt++ ) { partName = partList[partAt] ; sub( /\.md$/, "", partName ) ; if ( partName == wantItem ) { itemLinked = 1 ; } ; }
}
END { exit ( ownFound ? 0 : 1 ) ; }
