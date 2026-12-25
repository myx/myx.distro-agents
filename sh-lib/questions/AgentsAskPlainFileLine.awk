#!/usr/bin/env awk
## Takes the text of one field on standard input.
## Prints the first word that is a file name with a line number, and nothing where there is none.
{
	wordTotal = split( $0, wordList, " " ) ;
	for ( wordNo = 1 ; wordNo <= wordTotal ; wordNo++ ) {
		if ( wordList[wordNo] ~ /^[A-Za-z0-9_.-]+\.[A-Za-z0-9]+:[0-9]+[,.:;]?$/ ) { print wordList[wordNo] ; exit ; }
	} ;
} ;
