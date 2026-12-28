#!/usr/bin/env awk
## Takes -v wantText (`documented` or `missing`) and one or more include files.
## Prints the function names their `##` lines document, or only those a file documents and does not define, one a line, with the file where more than one is read.
function docName(lineText,   restText, nameText, tailText) {
	if (lineText !~ /^## Agents[A-Za-z0-9]+/) { return "" ; }
	restText = lineText ; sub(/^## /, "", restText) ; sub(/^[A-Za-z0-9]+/, "", restText) ;
	if (restText != "" && restText !~ /^ /) { return "" ; }
	nameText = lineText ; sub(/^## /, "", nameText) ; sub(/[ ].*/, "", nameText) ;
	tailText = restText ; sub(/^ +/, "", tailText) ;
	if (tailText == "" || tailText ~ /^(--|<)/) { return nameText ; }
	return "" ;
}
function defName(lineText,   wordText) {
	wordText = lineText ;
	if (wordText ~ /^[ \t]*#/) { return "" ; }
	sub(/^[ \t]*/, "", wordText) ; sub(/^function[ \t]+/, "", wordText) ;
	if (wordText !~ /^[A-Za-z_][A-Za-z0-9_]*[ \t]*\(\)/) { return "" ; }
	sub(/[ \t]*\(\).*/, "", wordText) ;
	return wordText ;
}
{ defText = defName($0) ; if (defText != "") { defSet[FILENAME, defText] = 1 ; next ; } ; docText = docName($0) ; if (docText != "") { docSet[FILENAME, docText] = 1 ; } ; }
END {
	for (docKey in docSet) {
		if (wantText == "missing" && (docKey in defSet)) { continue ; }
		split(docKey, docPart, SUBSEP) ;
		print (ARGC > 2 ? docPart[2] " " docPart[1] : docPart[2]) ;
	}
}
