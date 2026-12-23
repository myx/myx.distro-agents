## The client side of a board sync: the frames a rig sent, applied to the cache. Needs LC_ALL=C, -v cache (the board folder of the cache), -v states (the board’s states, spaces between),
## and -v manifestOut (the file the new manifest is written to).
## Takes two files: the manifest, the line `# manifest` and then a line `key stamp` for each item the cache holds, then the frames, a line each. The line `# manifest` keeps an empty manifest from being read as frames.
## Writes each `item` frame whose key is a board item (`state/name.md`, a state of the board, a name of letters, digits, dot, hyphen and underscore, no `..`) and whose stamp is `crc-size`, under the cache. A frame
## that is none of these is counted and written nowhere. Gives `GONE <TAB> key` for each `gone` frame of a key held, and last `SUMMARY <TAB> changed <TAB> gone <TAB> refused`.
function keyValid(key,   state, name) {
	if ( key !~ /^[a-z]+\/[A-Za-z0-9][A-Za-z0-9._-]*\.md$/ || index( key, ".." ) > 0 ) { return 0 ; }
	state = substr( key, 1, index( key, "/" ) - 1 )
	return ( state in known )
}
function unescape(text,   out, at, mark, hex) {
	out = ""
	while ( ( at = index( text, "\\" ) ) > 0 ) {
		out = out substr( text, 1, at - 1 ) ; mark = substr( text, at + 1, 1 )
		if ( mark == "n" ) { out = out "\n" ; }
		else if ( mark == "t" ) { out = out "\t" ; }
		else if ( mark == "r" ) { out = out "\r" ; }
		else if ( mark == "u" ) {
			hex = tolower( substr( text, at + 2, 4 ) )
			out = out ( hex ~ /^00[0-9a-f][0-9a-f]$/ ? sprintf( "%c", ( index( "0123456789abcdef", substr( hex, 3, 1 ) ) - 1 ) * 16 + index( "0123456789abcdef", substr( hex, 4, 1 ) ) - 1 ) : "?" )
			text = substr( text, at + 6 ) ; continue
		}
		else { out = out mark ; }
		text = substr( text, at + 2 )
	}
	return out text
}
BEGIN {
	stateCount = split( states, stateList, " " )
	for ( at = 1 ; at <= stateCount ; at++ ) { known[stateList[at]] = 1 ; }
}
FNR == NR { if ( $1 != "#" ) { held[$1] = $2 ; } ; next ; }
index( $0, "{\"op\":\"item\"," ) == 1 {
	keyStart = index( $0, "\"key\":\"" ) + 7 ; keyEnd = index( $0, "\",\"stamp\":\"" )
	stampEnd = index( $0, "\",\"content\":\"" )
	if ( keyEnd < keyStart || stampEnd < keyEnd ) { refused++ ; next ; }
	key = substr( $0, keyStart, keyEnd - keyStart ) ; stamp = substr( $0, keyEnd + 11, stampEnd - keyEnd - 11 )
	if ( !keyValid( key ) || stamp !~ /^[0-9]+-[0-9]+$/ ) { refused++ ; next ; }
	contentStart = stampEnd + 13
	printf "%s", unescape( substr( $0, contentStart, length( $0 ) - contentStart - 1 ) ) > ( cache "/" key )
	close( cache "/" key )
	held[key] = stamp ; changed++
	next
}
index( $0, "{\"op\":\"gone\"," ) == 1 {
	keyStart = index( $0, "\"key\":\"" ) + 7
	key = substr( $0, keyStart, length( $0 ) - keyStart - 1 )
	if ( !keyValid( key ) ) { refused++ ; next ; }
	if ( key in held ) { print "GONE\t" key ; delete held[key] ; gone++ ; }
	next
}
END {
	print "# manifest" > manifestOut
	for ( key in held ) { print key " " held[key] > manifestOut ; }
	close( manifestOut )
	printf "SUMMARY\t%d\t%d\t%d\n", changed, gone, refused
}
