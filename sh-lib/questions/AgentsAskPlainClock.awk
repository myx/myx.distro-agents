#!/usr/bin/env awk
## Takes the text of one field on standard input.
## Prints the first word that is a clock time, and nothing where there is none.
{
	wordTotal = split( $0, wordList, " " ) ;
	for ( wordNo = 1 ; wordNo <= wordTotal ; wordNo++ ) {
		wordText = wordList[wordNo] ;
		gsub( /^[[(]+/ , "", wordText ) ; gsub( /[]),.;!?]+$/ , "", wordText ) ;
		if ( match( wordText, /(^|[^0-9:])([01]?[0-9]|2[0-3]):[0-5][0-9]($|[^0-9])/ ) ) { print wordText ; exit ; }
	} ;
} ;
