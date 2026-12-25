#!/usr/bin/env awk
## Takes the options of an ask on standard input, one a line.
## Prints the first word of the first option that begins with both or neither, and nothing where there is none.
{
	lineText = $0 ;
	sub( /^[ \t]*(-|\*|•)?[ \t]*/ , "", lineText ) ;
	sub( /^[0-9]+[.):]?[ \t]+/ , "", lineText ) ;
	split( lineText, wordList, /[ \t]+/ ) ;
	wordText = wordList[1] ; gsub( /[,.:;!?]+$/ , "", wordText ) ;
	if ( tolower( wordText ) == "both" || tolower( wordText ) == "neither" ) { print wordText ; exit ; }
} ;
