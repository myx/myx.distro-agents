## AgentsRigSyntaxFields.awk -- `syntaxFields( helpPath, commandName, operationName )` reads the fields of an operation off its syntax line in a help file. It gives their number, or -1 where the file or the line is missing, or the line has a form it does not know.
## The fields stand in syntaxNames[1..], with syntaxLabels, syntaxKinds (text, number, flag, choice), syntaxNeeds (required, optional), syntaxOptions (joined by commas) and syntaxWords, the option word, empty for a value that stands alone.
## It knows `--name`, `--name <value>`, `--name one|two` and `<value>`, each alone or in square brackets. The option `--team-member` names who calls, so it is no field. Use with -f before the caller.
function syntaxFields( helpPath, commandName, operationName,   lineText, lineStart, lineFound, fieldCount, fieldText, fieldNeed, fieldWord, fieldValue, fieldName, fieldKind, fieldsSeen ){
	lineStart = "syntax: " commandName " " operationName " "
	while ( ! lineFound && ( getline lineText < helpPath ) > 0 ) {
		sub( /" >&2$/, "", lineText ) ; lineText = lineText " " ; lineFound = index( lineText, lineStart )
	}
	close( helpPath )
	if ( ! lineFound ) { return -1 ; }
	lineText = substr( lineText, lineFound + length( lineStart ) )
	while ( match( lineText, /^ *(\[[^][]*\]|--[^ ]+ (<[^>]*>|[^][<( -][^ ]*)|[^ ]+) / ) ) {
		fieldText = substr( lineText, 1, RLENGTH ) ; lineText = substr( lineText, RLENGTH + 1 )
		gsub( /^ +| +$/, "", fieldText )
		fieldNeed = ( sub( /^\[/, "", fieldText ) ? "optional" : "required" )
		if ( fieldNeed == "optional" ) { sub( /\]$/, "", fieldText ) ; }
		if ( fieldText ~ /^--team-member / ) { continue ; }
		fieldWord = "" ; fieldValue = fieldText
		if ( match( fieldText, /^--[a-z][a-z0-9-]*/ ) ) { fieldWord = substr( fieldText, 1, RLENGTH ) ; fieldValue = substr( fieldText, RLENGTH + 2 ) ; }
		fieldName = ( fieldWord != "" ? substr( fieldWord, 3 ) : substr( fieldValue, 2, length( fieldValue ) - 2 ) )
		if ( fieldWord != "" && fieldText == fieldWord && fieldNeed == "optional" ) { fieldKind = "flag" ; }
		else if ( fieldValue ~ /^<[a-z][a-z0-9-]*>$/ ) { fieldKind = ( fieldValue ~ /^<(n|count|number)>$/ ? "number" : "text" ) ; }
		else if ( fieldWord != "" && fieldValue ~ /^[a-z0-9-]+(\|[a-z0-9-]+)+$/ ) { fieldKind = "choice" ; }
		else { return -1 ; }
		if ( fieldName in fieldsSeen ) { return -1 ; }
		fieldsSeen[fieldName] ; syntaxNames[++fieldCount] = fieldName ; syntaxWords[fieldCount] = fieldWord ; syntaxKinds[fieldCount] = fieldKind ; syntaxNeeds[fieldCount] = fieldNeed
		syntaxOptions[fieldCount] = "" ; if ( fieldKind == "choice" ) { gsub( /\|/, ",", fieldValue ) ; syntaxOptions[fieldCount] = fieldValue ; }
		syntaxLabels[fieldCount] = toupper( substr( fieldName, 1, 1 ) ) substr( fieldName, 2 ) ; gsub( /-/, " ", syntaxLabels[fieldCount] )
		if ( ( fieldKind == "text" || fieldKind == "number" ) && index( fieldName, substr( fieldValue, 2, length( fieldValue ) - 2 ) ) != 1 ) { syntaxLabels[fieldCount] = syntaxLabels[fieldCount] " (" substr( fieldValue, 2, length( fieldValue ) - 2 ) ")" ; }
	}
	return ( lineText ~ /^ *$/ ? fieldCount + 0 : -1 )
}
