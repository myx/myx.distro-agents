#!/usr/bin/env awk
## Takes a session chat file. With no -v: prints how many header lines it holds. With -v wantBlock=N: wantPart=header prints
## the Nth header without its time, wantPart=body prints the Nth block's lines, blank lines at its end trimmed.
/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ {
	blockCount++ ;
	inBlock = ( blockCount == wantBlock ) ;
	if ( inBlock && wantPart == "header" ) { sub( /^[^ ]* /, "" ) ; print ; exit ; }
	if ( inBlock ) { next ; }
}
inBlock { bodyLines[++bodyTotal] = $0 ; }
END {
	if ( wantBlock == "" ) { print blockCount + 0 ; exit ; }
	if ( wantPart != "body" ) { exit ; }
	while ( bodyTotal > 0 && bodyLines[bodyTotal] == "" ) { bodyTotal-- ; }
	for ( bodyAt = 1 ; bodyAt <= bodyTotal ; bodyAt++ ) { print bodyLines[bodyAt] ; }
}
