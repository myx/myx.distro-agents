## Takes a written state record; gives its frontmatter lines the lock does not own.
## Reads to the end: leaving early breaks the pipe of a large note under its writer.
NR == 1 { if ( $0 == "---" ) { inFront = 1 ; } ; next ; }
inFront {
	if ( $0 == "---" ) { inFront = 0 ; next ; }
	if ( $0 !~ /^(type|from|date|owner|state|recheck-date|session-id|processed-at): / ) { print ; }
}
