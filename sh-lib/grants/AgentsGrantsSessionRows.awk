## Takes the `grants` files of the stores of a session, a row `<kind>:<tool>:<target>:<granted by>:<time>:<ref>` each, and loads beside AgentsGrantsPattern.awk (-f both), for its grantsFieldDecode.
## Gives a row `<kind> <tool> <target as it is> <store> <granted by> <time>` for each grant, TAB-separated, `-` for an absent value, `<store>` being the folder of the session whose store holds it. A target holding a colon of its own
## spreads over more fields, and is joined again before it is decoded.
function dashOf( textValue ) {
	return ( textValue == "" ? "-" : textValue ) ;
}
BEGIN { FS = ":" ; OFS = "\t" ; }
NF >= 6 {
	storeName = FILENAME ;
	sub( /\/grants$/, "", storeName ) ; sub( /^.*\//, "", storeName ) ;
	targetText = $3 ;
	for ( partAt = 4 ; partAt <= NF - 3 ; partAt++ ) { targetText = targetText ":" $partAt ; } ;
	print dashOf( $1 ), dashOf( $2 ), dashOf( grantsFieldDecode( targetText ) ), dashOf( storeName ), dashOf( $( NF - 2 ) ), dashOf( $( NF - 1 ) ) ;
}
