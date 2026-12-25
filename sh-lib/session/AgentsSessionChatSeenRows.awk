#!/usr/bin/env awk

# Takes -v wantMember, the environment SEEN_NUMBERS (block numbers, spaced and bordered by spaces) and a session chat index file. Gives a stamps row
# `<block><TAB><ts><TAB><where><TAB><member>` for each listed block whose seen column (the sixth) does not hold the member yet.
$1 + 0 > 0 && index( ENVIRON["SEEN_NUMBERS"], " " $1 " " ) > 0 {
	seenCount = split( $6, seenList, "," ) ; seenHas = 0 ;
	for ( seenAt = 1 ; seenAt <= seenCount ; seenAt++ ) { if ( seenList[seenAt] == wantMember ) { seenHas = 1 ; } ; }
	if ( ! seenHas ) { printf "%s\t%s\t%s\t%s\n", $1, $2, $3, wantMember ; }
}
