## The rig side of a board sync: what the client does not hold, as frames. Needs LC_ALL=C and -v root, the board’s folder with its closing slash.
## Takes rows on stdin: first `M <TAB> key <TAB> stamp` for each item the client holds, then the lines `cksum` gives for each item the board has: `crc size path`.
## Gives a JSON frame a line: `item` for each board item whose stamp (`crc-size`) the client does not hold, with its key (`state/name.md`) and its text, then `gone` for each key
## the client holds that the board no longer has. A text is read a line at a time and its lines are joined with \n; a file with no closing newline gets one.
function escape(text,   out, rest, at, mark) {
	out = "" ; rest = text
	while ( match( rest, specials ) ) {
		at = RSTART ; mark = substr( rest, at, 1 )
		out = out substr( rest, 1, at - 1 ) ( mark == "\\" ? "\\\\" : ( mark == "\"" ? "\\\"" : control[mark] ) )
		rest = substr( rest, at + 1 )
	}
	return out rest
}
BEGIN {
	FS = "\t"
	specials = "[\\\\\"" sprintf( "%c", 1 ) "-" sprintf( "%c", 31 ) "]"
	for ( code = 1 ; code <= 31 ; code++ ) { control[sprintf( "%c", code )] = sprintf( "\\u%04x", code ) ; }
	control["\t"] = "\\t" ; control["\r"] = "\\r"
}
$1 == "M" && NF == 3 { held[$2] = $3 ; next ; }
$1 == "M" { next ; }
{
	count = split( $0, parts, " " )
	if ( count < 3 ) { next ; }
	path = substr( $0, length( parts[1] ) + length( parts[2] ) + 3 )
	if ( index( path, root ) != 1 ) { next ; }
	key = substr( path, length( root ) + 1 ) ; stamp = parts[1] "-" parts[2]
	seen[key] = 1
	if ( held[key] == stamp ) { next ; }
	text = ""
	while ( ( getline line < path ) > 0 ) { text = text escape( line ) "\\n" ; }
	close( path )
	printf "{\"op\":\"item\",\"key\":\"%s\",\"stamp\":\"%s\",\"content\":\"%s\"}\n", key, stamp, text
}
END {
	for ( key in held ) { if ( !( key in seen ) ) { printf "{\"op\":\"gone\",\"key\":\"%s\"}\n", key ; } }
}
