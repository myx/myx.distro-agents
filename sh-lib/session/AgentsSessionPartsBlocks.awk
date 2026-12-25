## Takes the sessions store's Paths include, then its store include, with -v wantText (the names of the blocks wanted, spaced); gives each wanted block whole, a function from its first line to its closing
## `}` or a variable line, once, a blank line between two blocks.
BEGIN { blockCount = split(wantText, blockList, " ") ; for (blockIndex = 1 ; blockIndex <= blockCount ; blockIndex++) wantedMap[blockList[blockIndex]] = 1 ; }
/^[A-Za-z_][A-Za-z0-9_]*(\(\)|=)/ {
	blockName = $0 ; sub(/[\(\)=].*/, "", blockName)
	if (blockName in wantedMap) {
		if (printedMap[blockName]++) next
		if (printedAny) print ""
		printedAny = 1
		if (index($0, "()") > 0) insideFlag = 1
		print
		next
	}
}
!insideFlag { next ; }
{ print ; }
$0 == "}" { insideFlag = 0 ; }
END { printf "" ; }
