#!/usr/bin/env awk

# Takes shell files. Prints `<file>:<line> <name> literal` for each awk -v whose value is a $'...' literal holding \n, and
# `<file>:<line> <name> variable:<var>` for each awk -v fed a variable that the same file assigns, or appends to, with a $'\n' that is not cut at a newline.

BEGIN { quoteChar = "'" ; nlToken = "$" quoteChar "\\n" quoteChar ; }

## The word an assignment gives: up to the first blank or ; outside quotes and $( ), as the shell ends it.
function wordOf( wordText,   charIndex, charText, inDouble, inSingle, parenDepth ) {
	inDouble = 0 ; inSingle = 0 ; parenDepth = 0 ;
	for ( charIndex = 1 ; charIndex <= length( wordText ) ; charIndex++ ) {
		charText = substr( wordText, charIndex, 1 ) ;
		if ( inSingle ) { if ( charText == quoteChar ) { inSingle = 0 ; } ; continue ; } ;
		if ( charText == "\\" ) { charIndex++ ; continue ; } ;
		if ( charText == "\"" ) { inDouble = ! inDouble ; continue ; } ;
		if ( charText == "$" && substr( wordText, charIndex + 1, 1 ) == "(" ) { parenDepth++ ; charIndex++ ; continue ; } ;
		if ( charText == ")" && parenDepth > 0 ) { parenDepth-- ; continue ; } ;
		if ( charText == quoteChar && ! inDouble ) { inSingle = 1 ; continue ; } ;
		if ( ! inDouble && parenDepth == 0 && ( charText == " " || charText == "\t" || charText == ";" || charText == ")" ) ) { return substr( wordText, 1, charIndex - 1 ) ; } ;
	} ;
	return wordText ;
}

function settleSites(   siteAt ) {
	for ( siteAt = 1 ; siteAt <= siteCount ; siteAt++ ) { if ( siteVar[ siteAt ] in newlineVar ) { print siteWhere[ siteAt ] " " siteName[ siteAt ] " variable:" siteVar[ siteAt ] ; } ; } ;
	siteCount = 0 ; split( "", newlineVar ) ;
}

FNR == 1 { settleSites() ; }

{
	lineText = $0 ;
	## A variable given a newline: `name=` or `name+=`, its value holding the token and no cut at a newline.
	restText = lineText ;
	while ( match( restText, /[A-Za-z_][A-Za-z0-9_]*\+?=/ ) ) {
		nameText = substr( restText, RSTART, RLENGTH ) ; sub( /\+?=$/, "", nameText ) ;
		beforeChar = substr( restText, RSTART - 1, 1 ) ;
		valueText = substr( restText, RSTART + RLENGTH ) ;
		restText = valueText ;
		if ( RSTART > 1 && beforeChar ~ /[A-Za-z0-9_]/ ) { continue ; } ;
		## The name of a -v site is no assignment of the shell.
		if ( RSTART > 3 && substr( lineText, length( lineText ) - length( restText ) - RLENGTH - 2, 3 ) ~ /^-v[ \t]$/ ) { continue ; } ;
		valueText = wordOf( valueText ) ;
		if ( index( valueText, nlToken ) && ! index( valueText, "%" nlToken ) && ! index( valueText, "#*" nlToken ) && ! index( valueText, "%%" nlToken ) ) { newlineVar[ nameText ] = 1 ; } ;
	} ;
	## The -v sites of the line.
	restText = lineText ;
	while ( match( restText, /-v[ \t]+[A-Za-z_][A-Za-z0-9_]*=/ ) ) {
		nameText = substr( restText, RSTART, RLENGTH ) ; sub( /^-v[ \t]+/, "", nameText ) ; sub( /=$/, "", nameText ) ;
		valueText = substr( restText, RSTART + RLENGTH ) ;
		restText = valueText ;
		if ( substr( valueText, 1, 2 ) == "$" quoteChar ) {
			literalText = substr( valueText, 3 ) ; literalEnd = index( literalText, quoteChar ) ;
			if ( literalEnd && index( substr( literalText, 1, literalEnd - 1 ), "\\n" ) ) { print FILENAME ":" FNR " " nameText " literal" ; } ;
			continue ;
		} ;
		if ( substr( valueText, 1, 1 ) == "\"" ) { valueText = substr( valueText, 2 ) ; } ;
		if ( substr( valueText, 1, 1 ) != "$" ) { continue ; } ;
		valueText = substr( valueText, 2 ) ; bracedFlag = ( substr( valueText, 1, 1 ) == "{" ) ; if ( bracedFlag ) { valueText = substr( valueText, 2 ) ; } ;
		if ( ! match( valueText, /^[A-Za-z_][A-Za-z0-9_]*/ ) ) { continue ; } ;
		varText = substr( valueText, 1, RLENGTH ) ;
		if ( bracedFlag && index( substr( valueText, 1, index( valueText, "}" ) ), nlToken ) ) { continue ; } ;
		siteCount++ ; siteWhere[ siteCount ] = FILENAME ":" FNR ; siteName[ siteCount ] = nameText ; siteVar[ siteCount ] = varText ;
	} ;
}

END { settleSites() ; }
