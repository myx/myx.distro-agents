#!/usr/bin/env awk

# Takes board item files. Gives `<state folder>/<item file name><TAB><words>` for the first `blocked-on:` line of the front matter of each, the words with every run of characters other than letters, digits, dot, underscore and hyphen made one space.
FNR == 1 { fenceCount = 0 ; }
$0 == "---" { fenceCount++ ; next ; }
fenceCount != 1 { next ; }
index( $0, "blocked-on: " ) == 1 && ! ( FILENAME in onSeen ) {
	onSeen[FILENAME] = 1 ; onWords = substr( $0, 13 ) ; gsub( /[^A-Za-z0-9._-]+/, " ", onWords ) ;
	partCount = split( FILENAME, onPart, "/" ) ; printf "%s/%s\t%s\n", onPart[partCount - 1], onPart[partCount], onWords ;
}
