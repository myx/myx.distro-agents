#!/usr/bin/env awk

# Takes -F: and `grep -H` lines of `rc=` and `seconds=` from run receipts. Gives, in no order, a line `<test><TAB><run folder><TAB><rc or -><TAB><seconds or ->` for each test of each run folder.
{
	fileName = $1 ; sub( /^.*\//, "", fileName ) ; testName = fileName ; sub( /\.receipt$/, "", testName ) ;
	runName = $1 ; sub( /\/[^\/]*$/, "", runName ) ; sub( /^.*\//, "", runName ) ;
	valText = $0 ; sub( /^[^=]*=/, "", valText ) ;
	if ( $2 ~ /^rc=/ ) { rcOf[testName SUBSEP runName] = valText ; } else if ( $2 ~ /^seconds=/ ) { secOf[testName SUBSEP runName] = valText ; } ;
	seenKey[testName SUBSEP runName] = 1 ;
}
END { for ( keyAt in seenKey ) { split( keyAt, partList, SUBSEP ) ; print partList[1] "\t" partList[2] "\t" ( keyAt in rcOf ? rcOf[keyAt] : "-" ) "\t" ( keyAt in secOf ? secOf[keyAt] : "-" ) ; } ; }
