#!/usr/bin/env awk

## AgentsGrantsPattern.awk -- functions only, loaded with -f beside the program that uses them
## (AgentsGrantsIndexBuild.awk, AgentsGrantsSessionIndex.awk).
##
## A grant names its paths as a glob; a check matches a path with bash `[[ $path == $pattern ]]`,
## which always matches extended patterns (bash 3.2 included), and where a bare `*` crosses `/`.
## So a glob is translated once, here, into such a pattern:
##   /**  at the end    -> @(|/*)     the directory itself, or anything under it
##   /**/ in the middle -> @(/|/*/)   no directory, or any number of them
##   **   elsewhere     -> *          anything, `/` included (`docs/**.md`)
##   *                  -> *([!/])    within one path segment
##   ?                  -> [!/]
##   [...]              -> itself
## Every other character that a pattern reads specially is escaped, so it matches itself.

## One character as a pattern matches it literally.
function grantsLiteralChar( charText ) {
	return ( index( "*?[]\\()|!@+", charText ) > 0 ) ? "\\" charText : charText
}

## A text matched exactly: a resolved path a refusal names.
function grantsLiteral( literalText,    scanAt, outText ) {
	outText = ""
	for ( scanAt = 1 ; scanAt <= length( literalText ) ; scanAt++ ) outText = outText grantsLiteralChar( substr( literalText, scanAt, 1 ) )
	return outText
}

## A grant glob as a bash pattern. Empty, * and ** match anything.
function grantsGlobPattern( globText,    scanAt, itemTotal, charText, outText, closeAt ) {
	if ( globText == "" || globText == "*" || globText == "**" ) return "*"
	outText = "" ; itemTotal = length( globText )
	for ( scanAt = 1 ; scanAt <= itemTotal ; scanAt++ ) {
		charText = substr( globText, scanAt, 1 )
		if ( substr( globText, scanAt, 4 ) == "/**/" ) { outText = outText "@(/|/*/)" ; scanAt += 3 ; continue ; }
		if ( substr( globText, scanAt ) == "/**" ) { outText = outText "@(|/*)" ; break ; }
		if ( substr( globText, scanAt, 2 ) == "**" ) { outText = outText "*" ; scanAt++ ; continue ; }
		if ( charText == "*" ) { outText = outText "*([!/])" ; continue ; }
		if ( charText == "?" ) { outText = outText "[!/]" ; continue ; }
		if ( charText == "[" && ( closeAt = index( substr( globText, scanAt + 1 ), "]" ) ) > 1 ) { outText = outText "[" substr( globText, scanAt + 1, closeAt - 1 ) "]" ; scanAt += closeAt ; continue ; }
		outText = outText grantsLiteralChar( charText )
	}
	return outText
}

## A target a passed or set grant names, as AgentsToolsPermissionCovers reads it: empty, *
## and ** for anything, <path>/** for that path and everything under it, a URL prefix
## written <prefix>* for every URL starting with it, and nothing else a pattern.
function grantsCoversPattern( targetText ) {
	if ( targetText == "" || targetText == "*" || targetText == "**" ) return "*"
	if ( length( targetText ) > 3 && substr( targetText, length( targetText ) - 2 ) == "/**" ) return grantsLiteral( substr( targetText, 1, length( targetText ) - 3 ) ) "@(|/*)"
	if ( index( targetText, "://" ) > 0 && substr( targetText, length( targetText ) ) == "*" ) return grantsLiteral( substr( targetText, 1, length( targetText ) - 1 ) ) "*"
	return grantsLiteral( targetText )
}

## The literal directory a glob starts with: its segments up to the first one holding a
## glob character, without a trailing `/`.
function grantsGlobBase( globText,    itemTotal, segList, scanAt, outText ) {
	itemTotal = split( globText, segList, "/" ) ; outText = ""
	for ( scanAt = 2 ; scanAt <= itemTotal ; scanAt++ ) {
		if ( segList[scanAt] ~ /[*?[]/ ) break
		outText = outText "/" segList[scanAt]
	}
	return ( outText == "" ) ? "/" : outText
}

## A grants-file field back to its natural value: the grants escapes, then the record's own.
function grantsFieldDecode( fieldText ) {
	gsub( /%3A/, ":", fieldText ) ; gsub( /%2C/, ",", fieldText )
	gsub( /%0A/, "\n", fieldText ) ; gsub( /%0D/, "\r", fieldText ) ; gsub( /%20/, " ", fieldText ) ; gsub( /%09/, "\t", fieldText )
	gsub( /%25/, "%", fieldText )
	return fieldText
}
