## Takes the record of a run's own posts (`<key> <key> ...` a line, newest first), with -v advanceFile (a file of lines that replace them); gives the record with each line whose first two words an advance line repeats
## replaced by that advance line, every other line as it stood.
BEGIN {
	while ( ( getline lineText < advanceFile ) > 0 ) {
		split(lineText, wordParts, " ")
		replacedLines[wordParts[1] " " wordParts[2]] = lineText
	}
}
{
	split($0, wordParts, " ")
	keyName = wordParts[1] " " wordParts[2]
	print ( keyName in replacedLines ? replacedLines[keyName] : $0 )
}
