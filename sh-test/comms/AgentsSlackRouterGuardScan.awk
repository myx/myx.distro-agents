#!/usr/bin/env awk
## Takes the text of a shell router that holds `case` arms.
## Prints one line for each arm at any case depth: `fault` or `ok`, the depth it opened at, and its label.
## An arm is a fault where its statements are one load that a test can skip and one `return $?`, and nothing else.
function closeArm( atDepth,   labelText ) {
	labelText = labelAt[atDepth] ;
	labelAt[atDepth] = "" ;
	if ( atDepth < 1 ) { return ; } ;
	if ( loadAt[atDepth] == 1 && retAt[atDepth] == 1 && otherAt[atDepth] == 0 && skipGuardAt[atDepth] == 1 ) {
		printf "fault %d %s\n", atDepth, labelText ;
		return ;
	} ;
	printf "ok %d %s\n", atDepth, labelText ;
}
function judgePiece( atDepth, pieceText ) {
	gsub( /^[ \t]+|[ \t]+$/, "", pieceText ) ;
	if ( pieceText == "" ) { return ; } ;
	if ( pieceText == "return $?" ) { retAt[atDepth]++ ; return ; } ;
	if ( pieceText ~ /^\.[ \t]/ ) { loadAt[atDepth]++ ; return ; } ;
	if ( pieceText ~ /(\|\||&&)[ \t]*(\{[ \t]*)?\.[ \t]/ ) { loadAt[atDepth]++ ; skipGuardAt[atDepth] = 1 ; return ; } ;
	otherAt[atDepth]++ ;
}
function armBody( atDepth, bodyText,   closesHere, pieceCount, pieceAt, pieceTexts ) {
	sub( /^[ \t]+/, "", bodyText ) ;
	closesHere = 0 ;
	if ( bodyText ~ /^;;[ \t]*$/ ) { closeArm( atDepth ) ; return ; } ;
	if ( bodyText ~ /;;[ \t]*$/ ) { closesHere = 1 ; sub( /;;[ \t]*$/, "", bodyText ) ; } ;
	pieceCount = split( bodyText, pieceTexts, ";" ) ;
	for ( pieceAt = 1 ; pieceAt <= pieceCount ; pieceAt++ ) { judgePiece( atDepth, pieceTexts[pieceAt] ) ; } ;
	if ( closesHere == 1 ) { closeArm( atDepth ) ; } ;
}
{
	lineText = $0 ;
	sub( /[ \t]+$/, "", lineText ) ;
	if ( lineText ~ /^[ \t]*$/ ) { next ; } ;
	if ( lineText ~ /^[ \t]*#/ ) { next ; } ;
	if ( lineText ~ /^[ \t]*case[ \t]/ ) {
		if ( labelAt[caseDepth] != "" ) { otherAt[caseDepth]++ ; } ;
		caseDepth++ ;
		next ;
	} ;
	if ( lineText ~ /^[ \t]*esac[ \t]*$/ ) {
		if ( labelAt[caseDepth] != "" ) { closeArm( caseDepth ) ; } ;
		caseDepth-- ;
		if ( caseDepth < 0 ) { caseDepth = 0 ; } ;
		next ;
	} ;
	if ( caseDepth < 1 ) { next ; } ;
	if ( labelAt[caseDepth] == "" && match( lineText, /^[ \t]*[^) \t][^)]*\)/ ) ) {
		armLabel = substr( lineText, 1, RLENGTH ) ;
		sub( /^[ \t]*/, "", armLabel ) ;
		sub( /\)$/, "", armLabel ) ;
		labelAt[caseDepth] = armLabel ;
		loadAt[caseDepth] = 0 ;
		retAt[caseDepth] = 0 ;
		otherAt[caseDepth] = 0 ;
		skipGuardAt[caseDepth] = 0 ;
		armBody( caseDepth, substr( lineText, RLENGTH + 1 ) ) ;
		next ;
	} ;
	if ( labelAt[caseDepth] != "" ) { armBody( caseDepth, lineText ) ; } ;
}
END { if ( labelAt[caseDepth] != "" ) { closeArm( caseDepth ) ; } ; }
