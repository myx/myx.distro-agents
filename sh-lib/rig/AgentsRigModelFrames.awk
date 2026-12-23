## The frames of one answer of a provider, from its body on standard input and its headers in a file: `head` (the status and the headers), and a `chunk` for each line of the body at once as it comes.
## Needs LC_ALL=C and -v hdrfile=<the file curl wrote the headers to> -v usagefile=<where the usage line goes>. It gives no `end`: the caller gives it, after it has kept what the request cost.
## The usage line is `<input tokens> <output tokens> <bytes of the body> <status>`: the last `input_tokens` or `prompt_tokens` and the last `output_tokens` or `completion_tokens` the body said, since a stream says its
## running totals.
function escape(text,   out, rest, at, mark) {
	out = "" ; rest = text
	while ( match( rest, specials ) ) {
		at = RSTART ; mark = substr( rest, at, 1 )
		out = out substr( rest, 1, at - 1 ) ( mark == "\\" ? "\\\\" : ( mark == "\"" ? "\\\"" : control[mark] ) )
		rest = substr( rest, at + 1 )
	}
	return out rest
}
function head(   line, status, headers, name) {
	if ( sentHead ) { return ; }
	sentHead = 1 ; status = 0 ; headers = ""
	while ( ( getline line < hdrfile ) > 0 ) {
		sub( /\r$/, "", line )
		if ( line ~ /^HTTP\/[0-9.]+ [0-9]+/ ) { split( line, parts, " " ) ; status = parts[2] ; headers = "" ; continue ; }
		if ( line == "" ) { continue ; }
		name = tolower( substr( line, 1, index( line, ":" ) - 1 ) )
		if ( name == "transfer-encoding" || name == "connection" || name == "keep-alive" || name == "content-length" ) { continue ; }
		headers = headers line "\n"
	}
	close( hdrfile )
	httpStatus = status
	printf "{\"op\":\"head\",\"status\":%d,\"headers\":\"%s\"}\n", status, escape( headers )
	fflush()
}
function tokens(line, pattern,   value, rest) {
	rest = line
	while ( match( rest, pattern ) ) {
		value = substr( rest, RSTART, RLENGTH ) ; sub( /.*:[ \t]*/, "", value )
		found = value
		rest = substr( rest, RSTART + RLENGTH )
	}
}
BEGIN {
	specials = "[\\\\\"" sprintf( "%c", 1 ) "-" sprintf( "%c", 31 ) "]"
	for ( code = 1 ; code <= 31 ; code++ ) { control[sprintf( "%c", code )] = sprintf( "\\u%04x", code ) ; }
	control["\t"] = "\\t" ; control["\r"] = "\\r"
	inTokens = 0 ; outTokens = 0 ; bytes = 0 ; sentHead = 0 ; httpStatus = 0
}
{
	head()
	bytes += length( $0 ) + 1
	found = "" ; tokens( $0, "\"(input_tokens|prompt_tokens)\"[ \t]*:[ \t]*[0-9]+" ) ; if ( found != "" ) { inTokens = found + 0 ; }
	found = "" ; tokens( $0, "\"(output_tokens|completion_tokens)\"[ \t]*:[ \t]*[0-9]+" ) ; if ( found != "" ) { outTokens = found + 0 ; }
	printf "{\"op\":\"chunk\",\"data\":\"%s\\n\"}\n", escape( $0 )
	fflush()
}
END {
	head()
	printf "%d %d %d %d\n", inTokens, outTokens, bytes, httpStatus > usagefile
	close( usagefile )
	fflush()
}
