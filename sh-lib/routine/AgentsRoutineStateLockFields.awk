## Takes a stored state note; gives the frontmatter lines the lock owns, in their order.
NR == 1 { if ( $0 == "---" ) { inFront = 1 ; } ; next ; }
inFront {
	if ( $0 == "---" ) { exit ; }
	if ( $0 ~ /^(type|from|date|owner|state|recheck-date|session-id|processed-at): / ) { print ; }
}
