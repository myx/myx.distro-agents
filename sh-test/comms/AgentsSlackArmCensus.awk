#!/usr/bin/env awk
## Takes the text of a shell router that holds `case` arms.
## Prints one line for each arm at any case depth: its label, then each `$MDLT_ORIGIN/....include` path its body loads, in order.
function noteLoads( atDepth, loadText ) {
	while ( match( loadText, /\$MDLT_ORIGIN[^"]*\.include/ ) ) {
		loadCountAt[atDepth]++ ;
		loadAt[atDepth, loadCountAt[atDepth]] = substr( loadText, RSTART, RLENGTH ) ;
		loadText = substr( loadText, RSTART + RLENGTH ) ;
	} ;
}
function flushArm( atDepth,   loadPos, armLine ) {
	if ( atDepth < 1 || labelAt[atDepth] == "" ) { return ; } ;
	armLine = labelAt[atDepth] ;
	for ( loadPos = 1 ; loadPos <= loadCountAt[atDepth] ; loadPos++ ) { armLine = armLine " " loadAt[atDepth, loadPos] ; } ;
	printf "%s\n", armLine ;
	labelAt[atDepth] = "" ;
	loadCountAt[atDepth] = 0 ;
}
{
	lineText = $0 ;
	sub( /[ \t]+$/, "", lineText ) ;
	if ( lineText ~ /^[ \t]*$/ ) { next ; } ;
	if ( lineText ~ /^[ \t]*#/ ) { next ; } ;
	if ( lineText ~ /^[ \t]*case[ \t]/ ) { flushArm( depthLevel ) ; depthLevel++ ; next ; } ;
	if ( lineText ~ /^[ \t]*esac[ \t]*$/ ) { flushArm( depthLevel ) ; depthLevel-- ; if ( depthLevel < 0 ) { depthLevel = 0 ; } ; next ; } ;
	if ( depthLevel < 1 ) { next ; } ;
	if ( labelAt[depthLevel] == "" && match( lineText, /^[ \t]*[^) \t][^)]*\)/ ) ) {
		labelAt[depthLevel] = substr( lineText, 1, RLENGTH ) ;
		sub( /^[ \t]*/, "", labelAt[depthLevel] ) ;
		sub( /\)$/, "", labelAt[depthLevel] ) ;
		loadCountAt[depthLevel] = 0 ;
		noteLoads( depthLevel, substr( lineText, RLENGTH + 1 ) ) ;
		next ;
	} ;
	if ( labelAt[depthLevel] != "" ) {
		closesHere = 0 ;
		if ( lineText ~ /^[ \t]*;;[ \t]*$/ ) { closesHere = 1 ; lineText = "" ; }
		else if ( lineText ~ /;;[ \t]*$/ ) { closesHere = 1 ; sub( /;;[ \t]*$/, "", lineText ) ; } ;
		if ( lineText != "" ) { noteLoads( depthLevel, lineText ) ; } ;
		if ( closesHere == 1 ) { flushArm( depthLevel ) ; } ;
	} ;
}
END { flushArm( depthLevel ) ; }
