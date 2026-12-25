## AgentsWordingMatch.awk -- what a check row says about a file, one meaning for the model's CHECK and for the scorer.
## A file deleted by the model holds the one line @@DELETED@@ and is not there. A check on a file that is not there fails,
## `gone` aside. Matching ignores case. `except` is removed from every line before the pattern is looked for.

function fileRead( filePath,   rowText, allText, rowCount ) {
	allText = "" ; rowCount = 0
	while ( ( getline rowText < filePath ) > 0 ) allText = allText ( rowCount++ ? "\n" : "" ) rowText
	close( filePath ) ; return allText
}
function fileThere( filePath,   rowText, readResult ) {
	readResult = ( getline rowText < filePath ) ; close( filePath )
	return readResult >= 0 && rowText != "@@DELETED@@"
}
## 1 passed, 0 failed, -1 a type this does not know
function fileCheck( filePath, checkType, checkPattern, exceptPattern,   rowCount, lineAt, linePart, joinedText, wantCount, countRegex, hitCount ) {
	if ( checkType == "gone" ) return !fileThere( filePath )
	if ( checkType !~ /^(contains|lacks|exists|only_lines|line_count)$/ ) return -1
	if ( !fileThere( filePath ) ) return 0
	if ( checkType == "exists" ) return 1
	checkPattern = tolower( checkPattern ) ; exceptPattern = tolower( exceptPattern )
	if ( checkType == "line_count" ) { wantCount = checkPattern + 0 ; countRegex = substr( checkPattern, index( checkPattern, ":" ) + 1 ) ; }
	rowCount = split( tolower( fileRead( filePath ) ), linePart, "\n" )
	joinedText = "" ; hitCount = 0
	for ( lineAt = 1 ; lineAt <= rowCount ; lineAt++ ) {
		if ( exceptPattern != "" ) gsub( exceptPattern, "", linePart[lineAt] )
		if ( checkType == "lacks" && linePart[lineAt] ~ checkPattern ) return 0
		if ( checkType == "only_lines" && linePart[lineAt] ~ /[^ \t]/ && linePart[lineAt] !~ checkPattern ) return 0
		if ( checkType == "line_count" && linePart[lineAt] ~ countRegex ) hitCount++
		joinedText = joinedText ( lineAt > 1 ? "\n" : "" ) linePart[lineAt]
	}
	if ( checkType == "line_count" ) return hitCount == wantCount
	return checkType == "contains" ? joinedText ~ checkPattern : 1
}
