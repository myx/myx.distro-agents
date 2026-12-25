#!/usr/bin/env awk
## Takes the assignment whereName=<package folder name> and the help files of one folder.
## Prints `<where>/sh-lib/help/<file>:<line>: form-order: <group>` for a form group that holds the patch form and begins with another form, and `...: body-order: <group>` for a group that ranks its body-source forms out of order.
function firstForm( groupText,   firstText ) {
	firstText = groupText ;
	sub( /^[\[(]/, "", firstText ) ; sub( /\|.*/, "", firstText ) ;
	return firstText ;
}
function shortName( pathText,   nameText ) {
	nameText = pathText ; sub( /^.*\//, "", nameText ) ;
	return nameText ;
}
function sourceRank( formText,   bareText ) {
	bareText = formText ;
	sub( /^[\[(]/, "", bareText ) ; sub( /[\])]$/, "", bareText ) ;
	if ( bareText ~ /^<text\.\.\.>$/ || bareText ~ /^<body\.\.\.>$/ || bareText ~ /^--message / || bareText ~ /^--text / || bareText ~ /^--message-text / ) { return 1 ; } ;
	if ( bareText == "--from-stdin" ) { return 2 ; } ;
	if ( bareText ~ /^--from-file / || bareText ~ /^--message-text-from-file / ) { return 3 ; } ;
	return 0 ;
}
function bodyRow( groupText,   partList, partCount, rankAt, rankValue, seenLast ) {
	partCount = split( groupText, partList, "|" ) ;
	seenLast = 0 ;
	for ( rankAt = 1 ; rankAt <= partCount ; rankAt++ ) {
		rankValue = sourceRank( partList[ rankAt ] ) ;
		if ( rankValue == 0 ) { continue ; } ;
		if ( rankValue < seenLast ) {
			printf "%s/sh-lib/help/%s:%d: body-order: %s\n", whereName, shortName( FILENAME ), FNR, groupText ;
			return ;
		} ;
		seenLast = rankValue ;
	} ;
}
{
	lineText = $0 ; lineSize = length( lineText ) ; atIndex = 1 ;
	while ( atIndex <= lineSize ) {
		leadChar = substr( lineText, atIndex, 1 ) ;
		if ( leadChar != "[" && leadChar != "(" ) { atIndex++ ; continue ; } ;
		depthCount = 0 ; endIndex = atIndex ;
		while ( endIndex <= lineSize ) {
			charText = substr( lineText, endIndex, 1 ) ;
			if ( charText == "[" || charText == "(" ) { depthCount++ ; }
			else if ( charText == "]" || charText == ")" ) { depthCount-- ; if ( depthCount == 0 ) { break ; } ; } ;
			endIndex++ ;
		} ;
		if ( depthCount != 0 ) { break ; } ;
		groupText = substr( lineText, atIndex, endIndex - atIndex + 1 ) ; atIndex = endIndex + 1 ;
		if ( index( groupText, "--edit-patch-from-stdin" ) > 0 && firstForm( groupText ) != "--edit-patch-from-stdin" ) {
			printf "%s/sh-lib/help/%s:%d: form-order: %s\n", whereName, shortName( FILENAME ), FNR, groupText ;
		} ;
		bodyRow( groupText ) ;
	} ;
}
