## Takes the watched posts of a member, a line each (`<channel>:<thread> <ts> <address> <last ts> <last own ts> ... <due epoch>`), and -v nowEpoch; gives two lines:
## the indexes of the posts another line of the same thread covers (a top post never is), each followed by a space, then the indexes in the order of their due moment.
function newerThan( firstTs, otherTs ) { return ( firstTs + 0 > otherTs + 0 ) ; }
NF >= 2 {
	rowCount++ ; whereOf[rowCount] = $1 ; tsOf[rowCount] = $2 ; addrOf[rowCount] = ( $3 == "" ? "-" : $3 ) ; threadPart = $1 ; sub( /^.*:/, "", threadPart )
	fromOf[rowCount] = $2 ; if ( $4 != "-" && $4 != "" && newerThan( $4, $2 ) ) fromOf[rowCount] = $4
	isTop[rowCount] = ( threadPart == $2 )
	quietFrom = int( $2 ) ; if ( $4 ~ /^[0-9]/ && int( $4 ) > quietFrom ) quietFrom = int( $4 ) ; if ( $5 ~ /^[0-9]/ && int( $5 ) > quietFrom ) quietFrom = int( $5 )
	quietFor = nowEpoch - quietFrom ; if ( quietFor < 0 ) quietFor = 0 ; if ( quietFor > 1900 ) quietFor = 1900
	dueAt[rowCount] = ( $8 ~ /^[0-9]+$/ && $8 + 0 > 0 ? $8 + 5 + int( quietFor / 20 ) : 0 )
}
END {
	for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) {
		if ( isTop[rowAt] ) continue
		for ( otherAt = 1 ; otherAt <= rowCount ; otherAt++ ) {
			if ( otherAt == rowAt || whereOf[otherAt] != whereOf[rowAt] ) continue
			if ( ! isTop[otherAt] && addrOf[otherAt] != addrOf[rowAt] ) continue
			if ( newerThan( fromOf[otherAt], fromOf[rowAt] ) ) continue
			if ( fromOf[otherAt] == fromOf[rowAt] && otherAt > rowAt ) continue
			printf "%d ", rowAt ; break
		}
	}
	printf "\n"
	for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) {
		for ( otherAt = rowAt - 1 ; otherAt >= 1 && dueAt[rowOrder[otherAt]] > dueAt[rowAt] ; otherAt-- ) rowOrder[otherAt + 1] = rowOrder[otherAt]
		rowOrder[otherAt + 1] = rowAt
	}
	for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) printf "%d ", rowOrder[rowAt]
}
