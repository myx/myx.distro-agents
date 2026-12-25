## Takes board items; gives `<item name> <owner> <mark>` for each one whose owner is a member and whose mark is urgent or important.
FNR == 1 { fenceCount = 0 ; fileId = FILENAME ; sub( /.*\//, "", fileId ) ; sub( /\.md$/, "", fileId ) ; ownerName = "" ; markName = "" ; }
$0 == "---" { if ( ++fenceCount > 1 ) { if ( ownerName != "" && ownerName != "human-owner" && ( markName == "urgent" || markName == "important" ) ) { print fileId, ownerName, markName ; } nextfile ; } next ; }
fenceCount == 1 && index( $0, "owner: " ) == 1 { ownerName = substr( $0, 8 ) ; }
fenceCount == 1 && index( $0, "mark: " ) == 1 { markName = substr( $0, 7 ) ; }
