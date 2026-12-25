## Takes ask records; reads each one's header fields once; gives `<ask name> TAB <owner>` for each ask whose status is `reply-pending` and whose kind is not `review`, the name the file's name without `.md`.
FNR == 1 { fenceCount = 0 ; askStatus = "" ; askKind = "" ; askOwnerName = "" ; askName = FILENAME ; sub( /^.*\//, "", askName ) ; sub( /\.md$/, "", askName ) ; }
$0 == "---" {
	if ( ++fenceCount == 2 ) {
		sub( /[[:space:]]+$/, "", askOwnerName ) ;
		sub( /[[:space:]]+$/, "", askStatus ) ;
		sub( /[[:space:]]+$/, "", askKind ) ;
		if ( askStatus == "reply-pending" && askKind != "review" ) printf "%s\t%s\n", askName, askOwnerName ;
	}
	next ;
}
fenceCount == 1 && index( $0, "status: " ) == 1 { askStatus = substr( $0, 9 ) ; }
fenceCount == 1 && index( $0, "kind: " ) == 1 { askKind = substr( $0, 7 ) ; }
fenceCount == 1 && index( $0, "owner: " ) == 1 { askOwnerName = substr( $0, 8 ) ; }
