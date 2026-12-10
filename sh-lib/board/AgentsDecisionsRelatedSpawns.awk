#!/usr/bin/env awk

# Takes spawn records. Prints each item name their front matter `spawns:`.

FNR == 1 { dashCount = 0 ; spawnsSeen = 0 ; }
$0 == "---" { dashCount++ ; next ; }
dashCount == 1 && ! spawnsSeen && index( $0, "spawns: " ) == 1 {
	spawnsSeen = 1 ; nameCount = split( substr( $0, 9 ), nameList, "," ) ;
	for ( nameAt = 1 ; nameAt <= nameCount ; nameAt++ ) { oneName = nameList[nameAt] ; gsub( /^ +| +$/, "", oneName ) ; print oneName ; }
}
