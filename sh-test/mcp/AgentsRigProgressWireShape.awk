#!/usr/bin/env awk
## Takes a wire file of the JSON-RPC lines a server sent, with the answer to request 2 among them.
## Prints `whole` where every line is one whole JSON-RPC object, the progress values rise, and no progress frame follows the answer. Prints `broken` otherwise.
!/^\{"jsonrpc":"2\.0",.*\}$/ { badFlag = 1 ; }
/"id":2,/ { doneFlag = 1 ; next ; }
/notifications\/progress/ {
	if ( doneFlag ) { badFlag = 1 ; }
	valueText = $0 ; sub( /.*"progress":/, "", valueText ) ; sub( /[^0-9].*/, "", valueText ) ;
	if ( valueText + 0 <= lastValue ) { badFlag = 1 ; } ; lastValue = valueText + 0 ;
}
END { print ( badFlag ? "broken" : "whole" ) ; }
