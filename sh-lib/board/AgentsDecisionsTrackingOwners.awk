#!/usr/bin/env awk

# Takes dispatch items, with -v item. Prints the owner of each one whose `tracks:` is that item.

FNR == 1 { fenceCount = 0 ; ownerName = "" ; tracksName = "" ; }
$0 == "---" { fenceCount++ ; if ( fenceCount > 1 ) { if ( tracksName == trackItem || tracksName == trackItem ".md" ) print ownerName ; nextfile ; } ; next ; }
fenceCount == 1 && index( $0, "owner: " ) == 1 && ownerName == "" { ownerName = substr( $0, 8 ) ; }
fenceCount == 1 && index( $0, "tracks: " ) == 1 && tracksName == "" { tracksName = substr( $0, 9 ) ; }
