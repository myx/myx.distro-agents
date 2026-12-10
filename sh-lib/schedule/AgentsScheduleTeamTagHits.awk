#!/usr/bin/env awk

# Takes a team-channel read, with TAG_MEMBER, TAG_MEMBER_ID and TAG_FLOOR in the environment. Prints the ts of the
# newest message after the floor that names the member, a TAB, and the newest such a person typed.

/^[0-9]+\.[0-9]+ \| / {
	if ( $1 + 0 <= ENVIRON["TAG_FLOOR"] + 0 ) next
	if ( ENVIRON["TAG_MEMBER_ID"] != "" && index( $0, "<@" ENVIRON["TAG_MEMBER_ID"] ">" ) > 0 ) { hitTs = $1 ; if ( index( $0, "[sender: " ) == 0 && $0 !~ /:[a-z0-9_+-]+: \*_[a-z0-9-]+_\*/ ) humanTs = $1 ; }
	else if ( index( $0, "@" ENVIRON["TAG_MEMBER"] ) > 0 ) { hitTs = $1 ; if ( index( $0, "[sender: " ) == 0 && $0 !~ /:[a-z0-9_+-]+: \*_[a-z0-9-]+_\*/ ) humanTs = $1 ; }
}
END { print hitTs "\t" humanTs ; }
