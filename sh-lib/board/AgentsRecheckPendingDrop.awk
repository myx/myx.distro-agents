#!/usr/bin/env awk

# Takes -v itemLabel and an item text with front matter. Gives the text without its `recheck-date:` front-matter line, and says so on standard error where a line was dropped.
{ bodyLine[ NR ] = $0 ; }
NR == 1 { inFront = ( $0 == "---" ) ; next ; }
inFront && $0 == "---" { inFront = 0 ; frontEnd = NR ; next ; }
END {
	for ( lineAt = 1 ; lineAt <= NR ; lineAt++ ) {
		if ( lineAt < frontEnd && index( bodyLine[ lineAt ], "recheck-date: " ) == 1 ) { recheckDropped = 1 ; continue ; }
		print bodyLine[ lineAt ] ;
	}
	if ( recheckDropped ) { print "# " itemLabel ": recheck-date not kept: its condition is absent, none or met, so the item is ready to start" > "/dev/stderr" ; }
}
