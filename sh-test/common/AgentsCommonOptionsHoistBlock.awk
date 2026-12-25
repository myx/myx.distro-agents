#!/usr/bin/env awk
## Takes two shell files, the front door and the contacts tool.
## Prints `found same` where the hoist block of `--team-member` is the same text in both, else `found DIFF:line <n>: <door line> ~ <contacts line>`.
## A block runs from its marker line to three lines after its `set -- "$hoistOperation"` line, read without indentation.
FNR == 1 { fileIndex++ ; blockOn = 0 ; linesLeft = 0 ; }
/THE TEAM MEMBER OPTION STANDS ANYWHERE/ { blockOn = 1 ; }
blockOn {
	sub( /^[ \t]+/, "" ) ;
	hoistBlock[fileIndex] = hoistBlock[fileIndex] $0 "\n" ;
	if ( $0 ~ /^set -- "\$hoistOperation"/ ) { linesLeft = 3 ; } ;
	if ( linesLeft > 0 && --linesLeft == 0 ) { nextfile ; } ;
}
END {
	blockFound = ( hoistBlock[1] != "" ? "found" : "" ) ;
	if ( hoistBlock[1] == hoistBlock[2] ) { printf "%s same", blockFound ; exit ; } ;
	doorCount = split( hoistBlock[1], doorLines, "\n" ) ;
	split( hoistBlock[2], contactLines, "\n" ) ;
	lineIndex = 1 ;
	while ( lineIndex <= doorCount && doorLines[lineIndex] == contactLines[lineIndex] ) { lineIndex++ ; } ;
	printf "%s DIFF:line %d: %s ~ %s", blockFound, lineIndex, doorLines[lineIndex], contactLines[lineIndex] ;
}
