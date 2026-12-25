#!/usr/bin/env awk
## Takes the context of an ask on standard input.
## Prints how many words it holds, a tab, and the word that is the 61st, or nothing after the tab where there are fewer.
{
	for ( wordNo = 1 ; wordNo <= NF ; wordNo++ ) {
		wordSum++ ;
		if ( wordSum == 61 ) { overText = $wordNo ; } ;
	} ;
}
END { printf "%d\t%s", wordSum, overText ; }
