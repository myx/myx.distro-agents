## The bare account ids a message body holds: not already a mention, nine characters or more.
## Takes: the body. Gives: each such id once, one per line.
{
	lineLeft = $0
	while ( match(lineLeft, /[UW][A-Z0-9]+/) ) {
		if ( RLENGTH >= 9 && ( RSTART == 1 || substr(lineLeft, RSTART - 1, 1) !~ /[@<A-Z0-9]/ ) && substr(lineLeft, RSTART + RLENGTH, 1) != ">" ) {
			foundId = substr(lineLeft, RSTART, RLENGTH)
			if ( ! ( foundId in idSeen ) ) { idSeen[foundId] = 1 ; print foundId ; }
		}
		lineLeft = substr(lineLeft, RSTART + RLENGTH)
	}
}
