## AgentsSlackHeaderSide.awk -- the side of one posted header line, read in one pass.
## Takes the JSON field text on standard input, -v headSep=<separator> and -v headSide=before|after.
## Prints the part of the first line on the asked side of the separator, its trailing dot dropped;
## prints nothing where the separator is absent.
{
	headLine = substr( $0, 2, length( $0 ) - 2 ) ; sub( /\\n.*/, "", headLine ) ; headAt = index( headLine, headSep ) ;
	if ( ! headAt ) { headOut = "" ; headDone = 1 ; next ; }
	if ( headSide == "before" ) { headOut = substr( headLine, 1, headAt - 1 ) ; headDone = 1 ; next ; }
	headRest = substr( headLine, headAt + length( headSep ) ) ; sub( /\.$/, "", headRest ) ; headOut = headRest ; headDone = 1 ; next ;
}
END { if ( headDone ) { print headOut ; } ; }
