#!/usr/bin/env awk
## Takes text lines.
## Prints the sentences of each line, one a line.
{ partCount = split( $0, partList, /[.!?]( |$)/ ) ; for ( partIndex = 1 ; partIndex <= partCount ; partIndex++ ) { if ( partList[partIndex] != "" ) { print partList[partIndex] ; } ; } ; }
