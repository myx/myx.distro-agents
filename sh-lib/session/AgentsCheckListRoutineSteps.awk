## Takes a routine's text as the run reads it, -v sessionId and -v spawnId, and ENVIRON["CHECKLIST_MEMBERS"] (the member names, a line each); gives the steps of its
## Opening steps, Steps and Closure steps, one name a line, in reading order, and `awaited: <step> from <member>` after a step for each nested line that names a member.
## A run that joins a session (the two ids differ) lists only the steps whose text begins `All participants`.
function lineLevel( headLine,   levelNo ) { levelNo = 0 ; while ( substr( headLine, levelNo + 1, 1 ) == "#" ) levelNo++ ; return levelNo ; }
BEGIN { memberCount = split( ENVIRON["CHECKLIST_MEMBERS"], memberOne, "\n" ) ; for ( memberIndex = 1 ; memberIndex <= memberCount ; memberIndex++ ) { gsub( /^[ \t]+|[ \t]+$/, "", memberOne[memberIndex] ) ; if ( memberOne[memberIndex] != "" ) memberSet[memberOne[memberIndex]] = 1 ; } ; }
/^#+ / {
	headLevel = lineLevel( $0 ) ; headText = substr( $0, headLevel + 2 ) ;
	if ( headLevel == 1 ) {
		if ( pendingText != "" && ( sessionId == spawnId || pendingAll ) ) print pendingText ;
		pendingText = "" ; inSteps = ( headText ~ /^(Opening steps|Steps|Closure steps)( of .*)?$/ ) ; stepsName = headText ; sub( / of .*$/, "", stepsName ) ;
		stepName = "" ;
		next ;
	}
	if ( ! inSteps || headText == stepsName ) next ;
	if ( pendingText != "" && headLevel <= pendingLevel && ( sessionId == spawnId || pendingAll ) ) print pendingText ;
	pendingText = headText ; pendingLevel = headLevel ; pendingAll = 0 ; pendingBody = 0 ; stepName = headText ;
	next ;
}
inSteps && /^[0-9]+\. \*\*/ {
	pendingText = "" ; stepText = $0 ; sub( /^[0-9]+\. \*\*/, "", stepText ) ; sub( /\*\*.*$/, "", stepText ) ;
	stepName = stepText ;
	if ( stepText != "" && ( sessionId == spawnId || $0 ~ /^[0-9]+\. \*\*[^*]*\*\*:? *All participants/ ) ) print stepText ;
}
inSteps && stepName != "" && /^[ \t]+- / {
	contributorName = $0 ; sub( /^[ \t]+- /, "", contributorName ) ; sub( /[ \t]*:.*$/, "", contributorName ) ;
	if ( ( contributorName in memberSet ) && ( sessionId == spawnId || pendingAll ) ) print "awaited: " stepName " from " contributorName ;
}
inSteps && pendingText != "" && ! pendingBody && NF { pendingBody = 1 ; pendingAll = ( $0 ~ /^All participants/ ) ; }
END { if ( pendingText != "" && ( sessionId == spawnId || pendingAll ) ) print pendingText ; }
