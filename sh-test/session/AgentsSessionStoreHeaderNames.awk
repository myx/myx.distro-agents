#!/usr/bin/env awk
## Takes -v wantText (`documented` or `missing`) and an include file.
## Prints the function names its `##` header documents, or only those it documents and does not define, one a line.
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
{ defText = defName($0) ; if (defText != "") { defSet[defText] = 1 ; next ; } ; docText = docName($0) ; if (docText != "") { docSet[docText] = 1 ; } ; }
END {
	for (docText in docSet) {
		if (wantText == "documented") { print docText ; continue ; }
		if (docText in defSet) { continue ; }
		print docText ;
	}
}
