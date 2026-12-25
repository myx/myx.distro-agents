## Takes a tool's manual, with -v toolName (`<entry>.fn.sh`), -v wantText (a name or a prefix ending in `-`, empty for every line) and -v formName (`first-form`, `operation-word` or empty);
## gives the `📘 syntax:` lines of that tool. A line answers a name that is any `--` word of it, alternatives and brackets taken apart. `first-form` gives one line for each operation name, its first.
## `operation-word` gives only a line a call may begin with that exact name: the leading optional groups and the first required word, no prefix.
{
	lineText = $0 ; sub( /^echo "/, "", lineText ) ; sub( /" >&2$/, "", lineText )
	if ( index( lineText, "📘 syntax: " ) != 1 ) next
	wordCount = split( substr( lineText, length( "📘 syntax: " ) + 1 ), wordList, " " ) ; opName = wordList[2] ; gsub( /[][]/, "", opName )
	if ( wordList[1] != toolName ) next
	if ( wantText != "" ) {
		wantNamed = 0 ; groupDepth = 0 ; leadDone = 0
		for ( wordAt = 2 ; wordAt <= wordCount && ! leadDone ; wordAt++ ) {
			altText = wordList[wordAt] ; gsub( /[][()<>]/, "", altText ) ; sub( /\.\.\.$/, "", altText ) ;
			altCount = split( altText, altWords, "|" ) ;
			for ( altAt = 1 ; altAt <= altCount ; altAt++ ) { if ( altWords[altAt] ~ /^--/ && ( altWords[altAt] == wantText || ( formName != "operation-word" && wantText ~ /-$/ && index( altWords[altAt], wantText ) == 1 ) ) ) wantNamed = 1 ; } ;
			if ( formName == "operation-word" ) { if ( groupDepth == 0 && substr( wordList[wordAt], 1, 1 ) != "[" ) leadDone = 1 ; groupDepth += gsub( /\[/, "[", wordList[wordAt] ) - gsub( /\]/, "]", wordList[wordAt] ) ; } ;
		}
		if ( ! wantNamed ) next
	}
	if ( formName == "first-form" ) { if ( opName in listedSet ) next ; listedSet[opName] = 1 ; }
	print lineText
}
