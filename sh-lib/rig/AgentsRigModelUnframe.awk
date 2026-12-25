## AgentsRigModelUnframe.awk -- the frames of a rig answer to an `http` frame on standard input, decoded in one process for the whole stream.
## It writes `STATUS <code>`, a line `H <header>` for each header, an empty line, then each `chunk` at once. The ending frame goes to codeFile as `end <rc>` or `denied <code> [<detail>]`, any other line as `other`.
## Needs LC_ALL=C and -v codeFile=<file>. Only the escapes of AgentsRigModelFrames.awk and AgentsToolsRigModelDeny are read: \\ \" \/ \b \f \n \r \t \u00XX.
function unframePut( putText, putToVar,   putCount, putParts, putAt, putPart, putCode, putRest, putValue, putDigit ){
	putCount = split( putText, putParts, "\\" )
	if ( putToVar ) { unframeAcc = unframeAcc putParts[1] ; } else { printf "%s", putParts[1] ; }
	for ( putAt = 2 ; putAt <= putCount ; putAt++ ) {
		putPart = putParts[putAt]
		if ( putPart == "" ) {
			if ( putToVar ) { unframeAcc = unframeAcc "\\" ; } else { printf "%s", "\\" ; }
			putAt++
			if ( putAt <= putCount ) { if ( putToVar ) { unframeAcc = unframeAcc putParts[putAt] ; } else { printf "%s", putParts[putAt] ; } ; }
			continue
		}
		putCode = substr( putPart, 1, 1 ) ; putRest = substr( putPart, 2 )
		if ( putCode == "u" ) {
			putValue = 0
			for ( putDigit = 1 ; putDigit <= 4 ; putDigit++ ) { putValue = putValue * 16 + index( "0123456789abcdef", tolower( substr( putRest, putDigit, 1 ) ) ) - 1 ; }
			putRest = substr( putRest, 5 ) ; putCode = ( putValue < 256 ? sprintf( "%c", putValue ) : "?" )
		} else if ( putCode in unframeEscapes ) { putCode = unframeEscapes[putCode] ; }
		if ( putToVar ) { unframeAcc = unframeAcc putCode putRest ; } else { printf "%s%s", putCode, putRest ; }
	}
}
function unframeFinish( finishText ){ print finishText > codeFile ; close( codeFile ) ; exit ; }
BEGIN {
	unframeEscapes["n"] = "\n" ; unframeEscapes["t"] = "\t" ; unframeEscapes["r"] = "\r" ; unframeEscapes["b"] = "\b" ; unframeEscapes["f"] = "\f" ; unframeEscapes["\""] = "\"" ; unframeEscapes["/"] = "/"
	statusMark = "\"httpStatus\":" ; headerMark = "\"headerText\":\"" ; returnMark = "\"returnCode\":" ; codeMark = "\"refuseCode\":\"" ; detailMark = "\"refuseDetail\":\""
	unframeChunk = "{\"frameOp\":\"chunk\",\"chunkData\":\""
}
{
	if ( match( $0, /,"requestId":"[A-Za-z0-9._-]*"/ ) && RSTART < 40 ) { $0 = substr( $0, 1, RSTART - 1 ) substr( $0, RSTART + RLENGTH ) ; }
	if ( index( $0, unframeChunk ) == 1 ) {
		unframePut( substr( $0, length( unframeChunk ) + 1, length( $0 ) - length( unframeChunk ) - 2 ), 0 )
		fflush()
	} else if ( $0 ~ /^\{"frameOp":"head",/ ) {
		match( $0, statusMark "[0-9]+" ) ; printf "STATUS %s\n", substr( $0, RSTART + length( statusMark ), RLENGTH - length( statusMark ) )
		lineAt = index( $0, headerMark ) ; unframeAcc = ""
		if ( lineAt > 0 ) { unframePut( substr( $0, lineAt + length( headerMark ), length( $0 ) - lineAt - length( headerMark ) - 1 ), 1 ) ; }
		lineCount = split( unframeAcc, lineParts, "\n" )
		for ( lineAt = 1 ; lineAt <= lineCount ; lineAt++ ) { if ( lineParts[lineAt] != "" ) { printf "H %s\n", lineParts[lineAt] ; } ; }
		printf "\n" ; fflush()
	} else if ( $0 ~ /^\{"frameOp":"end",/ ) {
		match( $0, returnMark "[0-9]+" ) ; unframeFinish( "end " substr( $0, RSTART + length( returnMark ), RLENGTH - length( returnMark ) ) )
	} else if ( $0 ~ /^\{"frameOp":"denied",/ ) {
		lineAt = index( $0, codeMark ) ; denyCode = substr( $0, lineAt + length( codeMark ) ) ; sub( /".*/, "", denyCode )
		denyDetail = "" ; lineAt = index( $0, detailMark )
		if ( lineAt > 0 ) { unframeAcc = "" ; unframePut( substr( $0, lineAt + length( detailMark ), length( $0 ) - lineAt - length( detailMark ) - 1 ), 1 ) ; denyDetail = " " unframeAcc ; }
		unframeFinish( "denied " denyCode denyDetail )
	} else { unframeFinish( "other" ) ; }
}
