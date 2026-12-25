#!/usr/bin/env awk
## Takes text files.
## Prints every word of them, a word being a run of letters, digits, underscores, dots and hyphens, one on a line.
{ wordCount = split( $0, wordList, /[^A-Za-z0-9_.-]+/ ) ; for ( wordAt = 1 ; wordAt <= wordCount ; wordAt++ ) { if ( wordList[wordAt] != "" ) { print wordList[wordAt] ; } ; } ; }
