#!/usr/bin/env awk

# Takes the files of the running, review, blocked and parked items of the board. Gives `<state><TAB><item><TAB><type><TAB><owner><TAB><session><TAB><spawn><TAB><blocked-on words>` for each, from its front matter, `-` for what it lacks.
function heldRow() {
	if ( heldPath != "" ) { printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\n", heldState, heldName, heldType, heldOwner, heldSession, heldSpawn, heldOn ; }
}
FNR == 1 { heldRow() ; fenceCount = 0 ; heldPath = FILENAME ; partCount = split( FILENAME, heldPart, "/" ) ; heldName = heldPart[partCount] ; heldState = heldPart[partCount - 1] ; heldType = "-" ; heldOwner = "-" ; heldSession = "-" ; heldSpawn = "-" ; heldOn = "-" ; }
$0 == "---" { fenceCount++ ; next ; }
fenceCount != 1 { next ; }
index( $0, "type: " ) == 1 { heldType = substr( $0, 7 ) ; next ; }
index( $0, "owner: " ) == 1 { heldOwner = substr( $0, 8 ) ; next ; }
index( $0, "session-id: " ) == 1 { heldSession = substr( $0, 13 ) ; next ; }
index( $0, "spawn-id: " ) == 1 { heldSpawn = substr( $0, 11 ) ; next ; }
index( $0, "blocked-on: " ) == 1 { heldOn = substr( $0, 13 ) ; gsub( /[^A-Za-z0-9._-]+/, " ", heldOn ) ; if ( heldOn ~ /^ *$/ ) { heldOn = "-" ; } ; next ; }
END { heldRow() ; }
