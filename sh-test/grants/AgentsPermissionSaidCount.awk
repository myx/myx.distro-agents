#!/usr/bin/env awk

# Takes -v textCount, that many fixed texts as the first operands, then post files. Prints how many files hold every text.

BEGIN { for ( argAt = 1 ; argAt <= textCount ; argAt++ ) { wantText[argAt] = ARGV[argAt] ; ARGV[argAt] = "" ; } ; }

FNR == 1 { fileCount++ ; }

{ for ( textAt = 1 ; textAt <= textCount ; textAt++ ) { if ( index( $0, wantText[textAt] ) ) { fileHas[fileCount, textAt] = 1 ; } ; } ; }

END {
	for ( fileAt = 1 ; fileAt <= fileCount ; fileAt++ ) {
		allFound = 1 ;
		for ( textAt = 1 ; textAt <= textCount ; textAt++ ) { if ( ! ( ( fileAt, textAt ) in fileHas ) ) { allFound = 0 ; } ; } ;
		saidCount += allFound ;
	} ;
	printf "%d", saidCount ;
}
