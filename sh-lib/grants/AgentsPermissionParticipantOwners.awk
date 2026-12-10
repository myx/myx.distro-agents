## Takes spawn records and -v ownSession, cowSession, parentSession; gives the owner of each record of those
## sessions, of a child of ownSession, or of the parent run, a line each.
FNR == 1 { fenceCount = 0 ; recSession = "" ; recSpawn = "" ; recParent = "" ; recOwner = "" ; }
$0 == "---" {
	fenceCount++ ;
	if ( fenceCount == 2 && recOwner != "" ) {
		if ( recSession == cowSession || recSession == ownSession || recSpawn == ownSession || recParent == ownSession || ( parentSession != "" && recSpawn == parentSession ) ) { print recOwner ; }
	}
	next ;
}
fenceCount == 1 && index( $0, "session-id: " ) == 1 { recSession = substr( $0, 13 ) ; }
fenceCount == 1 && index( $0, "spawn-id: " ) == 1 { recSpawn = substr( $0, 11 ) ; }
fenceCount == 1 && index( $0, "parent-spawn-id: " ) == 1 { recParent = substr( $0, 18 ) ; }
fenceCount == 1 && index( $0, "owner: " ) == 1 { recOwner = substr( $0, 8 ) ; }
