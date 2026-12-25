## AgentsRigModelFrames.awk -- a provider answer as frames: its body on standard input, its headers in a file. A `head` frame, then a `chunk` frame for each body line at once.
## Needs LC_ALL=C, -f AgentsRigJsonEmit.awk first, -v headerFile=<curl header file> and -v usageFile=<file for the usage line>. It writes no `end`.
## The usage line is `<input tokens> <output tokens> <body bytes> <status>`: the last count of each, cache tokens in the input.
function frameHead(   headLine, headStatus, headList, headName, headPart) {
	if ( headSent ) { return ; }
	headSent = 1 ; headStatus = 0 ; headList = ""
	while ( ( getline headLine < headerFile ) > 0 ) {
		sub( /\r$/, "", headLine )
		if ( headLine ~ /^HTTP\/[0-9.]+ [0-9]+/ ) { split( headLine, headPart, " " ) ; headStatus = headPart[2] ; headList = "" ; continue ; }
		if ( headLine == "" ) { continue ; }
		headName = tolower( substr( headLine, 1, index( headLine, ":" ) - 1 ) )
		if ( headName == "transfer-encoding" || headName == "connection" || headName == "keep-alive" || headName == "content-length" ) { continue ; }
		headList = headList headLine "\n"
	}
	close( headerFile )
	httpStatus = headStatus
	printf "{\"frameOp\":\"head\",\"httpStatus\":%d,\"headerText\":\"", headStatus ; emitText( headList ) ; printf "\"}\n"
	fflush()
}
function frameLast( lineText, linePattern,   lastValue, restText ) {
	restText = lineText ; lastValue = ""
	while ( match( restText, linePattern ) ) {
		lastValue = substr( restText, RSTART, RLENGTH ) ; sub( /.*:[ \t]*/, "", lastValue )
		restText = substr( restText, RSTART + RLENGTH )
	}
	return lastValue
}
function frameUsage() {
	printf "%d %d %d %d\n", inTokens + cacheWrite + cacheRead, outTokens, bodyBytes, httpStatus > usageFile
	close( usageFile )
}
BEGIN {
	inTokens = 0 ; cacheWrite = 0 ; cacheRead = 0 ; outTokens = 0 ; bodyBytes = 0 ; headSent = 0 ; httpStatus = 0
}
{
	frameHead()
	bodyBytes += length( $0 ) + 1
	lineValue = frameLast( $0, "\"(input_tokens|prompt_tokens)\"[ \t]*:[ \t]*[0-9]+" ) ; if ( lineValue != "" ) { inTokens = lineValue + 0 ; }
	lineValue = frameLast( $0, "\"cache_creation_input_tokens\"[ \t]*:[ \t]*[0-9]+" ) ; if ( lineValue != "" ) { cacheWrite = lineValue + 0 ; }
	lineValue = frameLast( $0, "\"cache_read_input_tokens\"[ \t]*:[ \t]*[0-9]+" ) ; if ( lineValue != "" ) { cacheRead = lineValue + 0 ; }
	lineValue = frameLast( $0, "\"(output_tokens|completion_tokens)\"[ \t]*:[ \t]*[0-9]+" ) ; if ( lineValue != "" ) { outTokens = lineValue + 0 ; }
	printf "{\"frameOp\":\"chunk\",\"chunkData\":\"" ; emitText( $0 ) ; printf "\\n\"}\n"
	fflush()
	tokenKey = inTokens "," cacheWrite "," cacheRead "," outTokens
	if ( tokenKey != tokenKept ) { frameUsage() ; tokenKept = tokenKey ; }
}
END {
	frameHead()
	frameUsage()
	fflush()
}
