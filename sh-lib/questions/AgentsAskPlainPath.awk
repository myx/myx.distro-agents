#!/usr/bin/env awk
## Takes the text of one field on standard input.
## Prints the first word that is a file path, and nothing where there is none.
{
	wordTotal = split( $0, wordList, " " ) ;
	for ( wordNo = 1 ; wordNo <= wordTotal ; wordNo++ ) {
		if ( wordList[wordNo] ~ /^[~]?\// ) { print wordList[wordNo] ; exit ; }
	} ;
} ;
