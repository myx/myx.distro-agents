## Takes the `<key>: <value>` lines of a routine's own roster keys; gives them, a key with no value taking the value of the kind routine's line,
## then the kind routine's lines of the keys the routine lacks. The kind routine's lines come in ENVIRON["FRONTMATTER_KIND"], since -v takes no newline.
BEGIN {
	kindCount = split( ENVIRON["FRONTMATTER_KIND"], kindLines, "\n" ) ;
	for ( lineAt = 1 ; lineAt <= kindCount ; lineAt++ ) {
		if ( kindLines[lineAt] == "" ) { continue ; }
		valueAt = index( kindLines[lineAt], ": " ) ; if ( valueAt == 0 ) { continue ; }
		kindKey = substr( kindLines[lineAt], 1, valueAt - 1 ) ;
		kindVal[kindKey] = substr( kindLines[lineAt], valueAt + 2 ) ; kindOrder[++kindOrderCount] = kindKey ;
	}
}
{
	valueAt = index( $0, ": " ) ; lineKey = substr( $0, 1, valueAt - 1 ) ; lineValue = substr( $0, valueAt + 2 ) ;
	seenKey[lineKey] = 1 ;
	if ( lineValue == "" && ( lineKey in kindVal ) ) { lineValue = kindVal[lineKey] ; }
	printf "%s: %s\n", lineKey, lineValue ;
}
END {
	for ( orderAt = 1 ; orderAt <= kindOrderCount ; orderAt++ ) {
		kindKey = kindOrder[orderAt] ;
		if ( !( kindKey in seenKey ) ) { printf "%s: %s\n", kindKey, kindVal[kindKey] ; }
	}
}
