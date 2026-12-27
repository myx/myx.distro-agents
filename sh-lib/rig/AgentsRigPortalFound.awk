## AgentsRigPortalFound.awk -- the JSON answer of the knowledge lookup, one entry a line, as the frame `knowledge-found` of the rig portal: {query, words, entries, more}. `more` is true where entries were left out for their number.
## SEARCH_HELD in the environment lists the projects the person may read, a line each. Empty, with viewerTier tier-owner or tier-admin, it is every source. The lookup adds documents of whole repositories to any answer, so each entry is held against the list again.
## Below tier-admin an entry stays only from README.md or docs/ of such a project.
## Use as `LC_ALL=C awk -v viewerTier=<tier> -f AgentsRigJsonEmit.awk -f AgentsRigPortalFound.awk`, with SEARCH_TEXT, the words searched, in the environment.
## SEARCH_WORDS there, a word a line, are the words a question was looked up by. Its answers come best first, and five are kept. Empty, the text was no question.
BEGIN {
	entryLimit = ENVIRON["SEARCH_WORDS"] == "" ? 30 : 5
	heldCount = split( ENVIRON["SEARCH_HELD"], heldList, "\n" )
	for ( heldIndex = 1 ; heldIndex <= heldCount ; heldIndex++ ) { if ( heldList[heldIndex] != "" ) { heldProjects[heldList[heldIndex]] = 1 ; hasHeld = 1 ; } }
	printf "{\"command\":\"knowledge-found\",\"arguments\":{\"query\":\"" ; emitText( ENVIRON["SEARCH_TEXT"] ) ; printf "\",\"words\":["
	wordCount = split( ENVIRON["SEARCH_WORDS"], searchWords, "\n" )
	for ( wordIndex = 1 ; wordIndex <= wordCount ; wordIndex++ ) { printf "%s\"%s\"", ( wordIndex > 1 ? "," : "" ), searchWords[wordIndex] ; }
	printf "],\"entries\":["
}
match( $0, /^\{"source":"[^"]*"/ ) {
	if ( hasHeld || ( viewerTier != "tier-owner" && viewerTier != "tier-admin" ) ) {
		sourceDepth = split( substr( $0, 12, RLENGTH - 12 ), sourceParts, "/" )
		## `source/<project>/<file>`, and a project is as many parts deep as its own name
		projectName = "" ; projectDepth = 0
		for ( partIndex = 2 ; partIndex < sourceDepth ; partIndex++ ) {
			projectName = projectName ( partIndex > 2 ? "/" : "" ) sourceParts[partIndex]
			if ( projectName in heldProjects ) { projectDepth = partIndex ; break ; }
		}
		if ( sourceParts[1] != "source" || projectDepth == 0 ) { next ; }
		if ( viewerTier != "tier-owner" && viewerTier != "tier-admin" && sourceParts[projectDepth + 1] != "docs" && ! ( sourceDepth == projectDepth + 1 && sourceParts[sourceDepth] == "README.md" ) ) { next ; }
	}
	if ( ++entryCount > entryLimit ) { next ; }
	sub( /,$/, "" )
	printf "%s%s", ( entryCount > 1 ? "," : "" ), $0
}
END { printf "],\"more\":%s}}\n", ( entryCount > entryLimit ? "true" : "false" ) ; }
