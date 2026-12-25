#!/usr/bin/env awk

# Takes board items, with -v askId, ownName and trackedName. Prints each other item whose condition or blocked-on names the ask.

FNR == 1 { fenceCount = 0 ; itemName = FILENAME ; sub( /^.*\//, "", itemName ) ; sub( /\.md$/, "", itemName ) ; }
$0 == "---" { fenceCount++ ; if ( fenceCount > 1 ) nextfile ; next ; }
fenceCount == 1 && ( index( $0, "condition: " ) == 1 || index( $0, "blocked-on: " ) == 1 ) && index( $0, askId ) && itemName != ownName && itemName != trackedName { print itemName ; nextfile ; }
