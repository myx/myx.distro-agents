#!/usr/bin/env awk
## Takes include and script files.
## Prints `<file>|<function>|<line>` for each write onto a run record that stands outside AgentsSpawnRecordWrite and AgentsSpawnRecordRemove.
function splitWords( lineText, wordList,   charAt, charText, partCount, wordText ) {
	partCount = 0 ; wordText = "" ;
	for ( charAt = 1 ; charAt <= length( lineText ) ; charAt++ ) {
		charText = substr( lineText, charAt, 1 ) ;
		if ( inSingle ) { if ( charText == "\x27" ) { inSingle = 0 ; } ; continue ; }
		if ( charText == "\\" ) { wordText = wordText substr( lineText, charAt, 2 ) ; charAt++ ; continue ; }
		if ( charText == "\"" ) { inDouble = ! inDouble ; wordText = wordText charText ; continue ; }
		if ( charText == "\x27" && ! inDouble ) { inSingle = 1 ; continue ; }
		if ( charText == "(" && ( ! inDouble || substr( lineText, charAt - 1, 1 ) == "$" ) ) { parenQuote[++parenDepth] = inDouble ; inDouble = 0 ; wordText = wordText charText ; continue ; }
		if ( charText == ")" && parenDepth > 0 && ! inDouble ) { inDouble = parenQuote[parenDepth--] ; wordText = wordText charText ; continue ; }
		if ( ! inDouble && parenDepth == 0 && ( charText == " " || charText == "\t" || charText == ";" ) ) {
			if ( wordText != "" ) { wordList[++partCount] = wordText ; }
			if ( charText == ";" ) { wordList[++partCount] = ";" ; }
			wordText = "" ; continue ;
		}
		wordText = wordText charText ;
	}
	if ( wordText != "" && ! inSingle && ! inDouble && parenDepth == 0 ) { wordList[++partCount] = wordText ; }
	return partCount ;
}
function bareName( wordText,   nameText ) {
	nameText = wordText ; gsub( /^"|"$/, "", nameText ) ;
	if ( nameText !~ /^\$\{?[A-Za-z0-9_]+\}?$/ ) { return "" ; }
	gsub( /[${}]/, "", nameText ) ;
	return nameText ;
}
function isRecord( wordText, kindName,   nameText, plainText ) {
	plainText = wordText ; gsub( /^"|"$/, "", plainText ) ;
	if ( plainText ~ /\.spawn\.md$/ ) { return 1 ; }
	nameText = bareName( wordText ) ;
	if ( nameText != "" && ( ( scopeKey SUBSEP nameText ) in recordVar ) ) { return 1 ; }
	if ( nameText ~ /^[1-9]$/ && ( nameText in recordParam ) ) { return 1 ; }
	if ( kindName == "rm" && nameText != "" && ( ( scopeKey SUBSEP nameText ) in folderVar ) ) { return 1 ; }
	if ( kindName == "rm" && plainText ~ /agents\/spawned/ ) { return 1 ; }
	return 0 ;
}
function isEnd( wordText ) { return wordText ~ /^(;|;;|&&|\|\||\||\}|\)|then|do|done|fi|else)$/ || wordText ~ /^[0-9]*>/ ; }
function reportWrite( ) { if ( fnName != "AgentsSpawnRecordWrite" && fnName != "AgentsSpawnRecordRemove" ) { print FILENAME "|" fnName "|" FNR ; } ; }
FNR == 1 { fnName = "" ; scopeKey = FILENAME SUBSEP "" ; split( "", recordParam ) ; inSingle = 0 ; inDouble = 0 ; parenDepth = 0 ; }
/^[A-Za-z_][A-Za-z0-9_]*\(\)[ \t]*\{/ {
	fnName = $0 ; sub( /\(\).*/, "", fnName ) ; scopeKey = FILENAME SUBSEP fnName ; split( "", recordParam ) ;
	paramText = $0 ; if ( sub( /^[^#]*##[ \t]*/, "", paramText ) ) { paramCount = split( paramText, paramName, /, */ ) ; for ( wordAt = 1 ; wordAt <= paramCount ; wordAt++ ) { if ( paramName[wordAt] ~ /spawn record|run record|parent record|tracking file/ ) { recordParam[wordAt] = 1 ; } ; } ; }
	next ;
}
/^\}/ { fnName = "" ; scopeKey = FILENAME SUBSEP "" ; split( "", recordParam ) ; next ; }
/^[ \t]*#/ { next ; }
{
	split( "", wordItems ) ; wordCount = splitWords( $0, wordItems ) ;
	for ( wordAt = 1 ; wordAt <= wordCount ; wordAt++ ) {
		wordText = wordItems[wordAt] ;
		if ( wordText ~ /^(local )?[A-Za-z_][A-Za-z0-9_]*=/ ) {
			nameText = wordText ; sub( /=.*/, "", nameText ) ; valueText = wordText ; sub( /^[^=]*=/, "", valueText ) ;
			fromName = bareName( valueText ) ;
			if ( valueText ~ /\.spawn\.md"?$/ || valueText ~ /AgentsToolsSessionRoutineStackRecord|AgentsSessionRun(Own)?RecordInto|AgentsToolsSessionStoreSpawnRecordFindInto/ \
				|| ( fromName ~ /^[1-9]$/ && ( fromName in recordParam ) ) || ( fromName != "" && ( ( scopeKey SUBSEP fromName ) in recordVar ) ) ) { recordVar[scopeKey, nameText] = 1 ; }
			if ( valueText ~ /agents\/spawned"?$|agentsSpawnedStoreLeaf"?$/ || ( fromName != "" && ( ( scopeKey SUBSEP fromName ) in folderVar ) ) ) { folderVar[scopeKey, nameText] = 1 ; }
		}
		if ( wordText ~ /^(AgentsToolsSessionStoreSpawnRecordInto|AgentsToolsSessionStoreSpawnRecordFindInto|AgentsToolsSessionStoreSessionRunOwnRecordInto|AgentsToolsSessionStoreSessionRunRecordInto)$/ && wordAt < wordCount ) { recordVar[scopeKey, wordItems[wordAt + 1]] = 1 ; }
		if ( wordText == "AgentsToolsSessionStorePathsSpawnedStoreDirInto" && wordAt < wordCount ) { folderVar[scopeKey, wordItems[wordAt + 1]] = 1 ; }
		if ( wordText == "for" && wordAt + 2 <= wordCount && wordItems[wordAt + 2] == "in" && wordAt + 3 <= wordCount ) {
			if ( wordItems[wordAt + 3] ~ /\.spawn\.md"?$/ ) { recordVar[scopeKey, wordItems[wordAt + 1]] = 1 ; }
			else if ( wordItems[wordAt + 3] ~ /spawned"?\/\*\/"?$|Root"?\/\*\/"?$/ && $0 ~ /spawn/ ) { folderVar[scopeKey, wordItems[wordAt + 1]] = 1 ; }
		}
		if ( ( wordText == ">" || wordText == ">>" ) && wordAt < wordCount && isRecord( wordItems[wordAt + 1], "write" ) ) { reportWrite( ) ; break ; }
		if ( wordText ~ /^>>?"/ && isRecord( substr( wordText, index( wordText, "\"" ) ), "write" ) ) { reportWrite( ) ; break ; }
		if ( wordText == "mv" || wordText == "cp" ) {
			lastText = "" ; for ( scanAt = wordAt + 1 ; scanAt <= wordCount && ! isEnd( wordItems[scanAt] ) ; scanAt++ ) { if ( wordItems[scanAt] !~ /^-/ ) { lastText = wordItems[scanAt] ; } ; }
			if ( lastText != "" && isRecord( lastText, "write" ) ) { reportWrite( ) ; break ; }
		}
		if ( wordText == "rm" ) {
			hitFlag = 0 ; for ( scanAt = wordAt + 1 ; scanAt <= wordCount && ! isEnd( wordItems[scanAt] ) ; scanAt++ ) { if ( wordItems[scanAt] !~ /^-/ && isRecord( wordItems[scanAt], "rm" ) ) { hitFlag = 1 ; } ; }
			if ( hitFlag ) { reportWrite( ) ; break ; }
		}
	}
}
