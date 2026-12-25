#!/usr/bin/env awk

# Takes the dispatcher script. Gives each operation word of its `--op|--other*)` arms, one a line, a trailing `*` taken off.
/^\t\t--[a-z0-9]/ && /\)[ \t]*$/ {
	armText = $0 ; sub( /^[ \t]+/, "", armText ) ; sub( /\)[ \t]*$/, "", armText ) ;
	altCount = split( armText, altWords, "|" ) ;
	for ( altNo = 1 ; altNo <= altCount ; altNo++ ) { altWord = altWords[altNo] ; sub( /\*$/, "", altWord ) ; if ( altWord ~ /^--/ ) { print altWord ; } ; } ;
}
