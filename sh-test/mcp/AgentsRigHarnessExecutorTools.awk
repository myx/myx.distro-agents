#!/usr/bin/env awk
## Takes the text of the harness tool core.
## Prints the name of each `AgentsHarnessTool<Name>` function that runs `eval "` or `bash -c ` outside a comment, once each, in the order they stand.
/^AgentsHarnessTool[A-Za-z]+\(\)/ {
	toolName = $0 ;
	sub( /^AgentsHarnessTool/, "", toolName ) ;
	sub( /\(\).*$/, "", toolName ) ;
	next ;
}
/^\}/ { toolName = "" ; next ; }
/^[[:space:]]*#/ { next ; }
toolName != "" && ( /eval "/ || /bash -c / ) {
	if ( ! seenTool[ toolName ]++ ) { print toolName ; }
}
