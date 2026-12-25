#!/usr/bin/env awk
## Takes one value on standard input.
## Prints it with each internal id and bare uuid replaced by `that one`.
{
	outText = "" ; wordTotal = split( $0, wordList, " " ) ;
	for ( wordNo = 1 ; wordNo <= wordTotal ; wordNo++ ) {
		wordText = wordList[wordNo] ; bareText = wordText ; gsub( /[][(),.:;?]/ , "", bareText ) ;
		saidText = wordText ;
		if ( bareText ~ /^[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f]-[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]$/ ) { saidText = "that one" ; }
		else if ( bareText ~ /^[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]$/ && bareText ~ /[a-f]/ ) { saidText = "that one" ; }
		else if ( bareText ~ /^(ask|refusal|task|dispatch|epic|inquiry|interview|note|reflection|warning|transcript|session|board)-/ ) {
			if ( bareText ~ /-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][TZ]/ || bareText ~ /-[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]($|-)/ ) { saidText = "that one" ; }
		} ;
		outText = outText ( outText == "" ? "" : " " ) saidText ;
	} ;
	print outText ;
} ;
