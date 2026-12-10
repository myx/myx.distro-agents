## The text of the result of call toolu_RIG in a request, JSON-escaped as sent. Takes the request body; prints that text.
{
	callHead = "\"tool_use_id\":\"toolu_RIG\",\"content\":\"" ;
	headAt = index( $0, callHead ) ;
	if ( headAt == 0 ) { next ; }
	restText = substr( $0, headAt + length( callHead ) ) ;
	outText = "" ;
	for ( charAt = 1 ; charAt <= length( restText ) ; charAt++ ) {
		oneChar = substr( restText, charAt, 1 ) ;
		if ( oneChar == "\\" ) { outText = outText oneChar substr( restText, charAt + 1, 1 ) ; charAt++ ; continue ; }
		if ( oneChar == "\"" ) { break ; }
		outText = outText oneChar ;
	}
	print outText ;
}
