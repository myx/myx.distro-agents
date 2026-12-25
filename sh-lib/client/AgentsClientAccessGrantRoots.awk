## Takes with awk -F : the permission grant rows (`<member>:<a>:<b>:<grant>`, the grant whole from the fourth field on, its own colons kept), with -v grantVerb (`Edit` or `Read`) and -v wantMember (empty for all);
## gives the narrowest directory each `<verb>(/path/glob)` grant of the member, or of `*`, can reach, a line each, once: the path up to the first segment that holds a glob character.
NF >= 4 && ( wantMember == "" || $1 == wantMember || $1 == "*" ) {
	grantText = substr( $0, length($1) + length($2) + length($3) + 4 )
	if ( index( grantText, grantVerb "(/" ) != 1 ) next
	grantPath = substr( grantText, length( grantVerb ) + 2, length( grantText ) - length( grantVerb ) - 2 )
	sub( /^\/\//, "/", grantPath )
	rootPath = ""
	segmentCount = split( grantPath, pathSegment, "/" )
	for ( segmentIndex = 2 ; segmentIndex <= segmentCount ; segmentIndex++ ) {
		if ( pathSegment[segmentIndex] ~ /[*?[]/ ) break
		rootPath = rootPath "/" pathSegment[segmentIndex]
	}
	if ( rootPath != "" && !seenRoot[rootPath]++ ) print rootPath ;
}
