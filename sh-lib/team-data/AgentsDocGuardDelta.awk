## Takes the fault rows of a document before a write, then the rows after it, with the path of the document in the environment GPATH; gives `<rule> TAB <full row>` for each fault the write
## introduces. A row is known by its rule and its text, without the path and the line number, so a line that moves is the same fault; each row of the before set takes away one of the after set.
FNR == 1 { fileNo++ ; }
{
	rowId = $0
	pathPrefix = ENVIRON["GPATH"] ":"
	if (index(rowId, pathPrefix) == 1) rowId = substr(rowId, length(pathPrefix) + 1)
	sub(/^[0-9]+: /, "", rowId)
	ruleName = rowId ; sub(/:.*$/, "", ruleName)
	if (fileNo == 1) { haveSet[rowId]++ ; next ; }
	if (haveSet[rowId] > 0) { haveSet[rowId]-- ; next ; }
	print ruleName "\t" $0
}
