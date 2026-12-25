#!/usr/bin/env awk
## Takes -v ownPath (the run's input folder), -v boxPath (its sandbox root) and a spawn brief.
## Prints `own` or `box`, the name and the path it resolves to, tab separated, once for each file the brief places in the sandbox.
function emitRow(whereName, tokenText, pathText) {
	if (tokenText in seenSet) { return ; }
	seenSet[tokenText] = 1 ;
	printf "%s\t%s\t%s\n", whereName, tokenText, pathText ;
}
{
	lastName = "" ;
	wordCount = split($0, wordList, /[^A-Za-z0-9_.\/-]+/) ;
	for (wordAt = 1; wordAt <= wordCount; wordAt++) {
		namedText = wordList[wordAt] ;
		sub(/^[.,]+/, "", namedText) ; sub(/[.,]+$/, "", namedText) ;
		if (namedText ~ /^input\/[A-Za-z0-9_.\/-]+\.md$/) { emitRow("box", namedText, boxPath "/" namedText) ; }
		if (namedText ~ /^[A-Za-z0-9_.-]+\.md$/) { lastName = namedText ; continue ; }
		if (namedText == "your" && lastName != "") {
			if (wordList[wordAt + 1] == "own" && wordList[wordAt + 2] == "input" && wordList[wordAt + 3] == "folder") { emitRow("own", lastName, ownPath "/" lastName) ; lastName = "" ; continue ; }
			if (wordList[wordAt + 1] == "sandbox") { emitRow("box", lastName, boxPath "/" lastName) ; lastName = "" ; continue ; }
		}
	}
}
