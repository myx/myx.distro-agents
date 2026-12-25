#!/usr/bin/env awk

# Takes a dispatch text. Gives each feature id written as `feature S<number>` or `feature S<number>.<number>`, upper case, once, a line each.
{
	restText = tolower( $0 ) ;
	while ( match( restText, /(^|[^a-z0-9_])feature +s[0-9]+(\.[0-9]+)?/ ) ) {
		epicId = substr( restText, RSTART, RLENGTH ) ; sub( /^.*feature +/, "", epicId ) ;
		if ( ! seenIds[epicId]++ ) { print toupper( epicId ) ; }
		restText = substr( restText, RSTART + RLENGTH ) ;
	}
}
