## Takes board item files; gives a row a file, `<path> <state> <recheck-date> <last-round-at> <condition>` with the fields apart by \x1c (never a tab: a tab is IFS whitespace, so `read`
## would collapse an empty field and shift the next into its place). The state is the folder of the item, the other three come from its frontmatter, the first condition only.
function dueRow(pathText, stateName, recheckText, lastRound, conditionText) {
	printf "%s\x1c%s\x1c%s\x1c%s\x1c%s\n", pathText, stateName, recheckText, lastRound, conditionText ;
}
FNR == 1 {
	if (seenPath != "") { dueRow(seenPath, seenState, seenRecheck, seenLast, seenCondition) ; } ;
	frontFlag = 0 ; seenPath = FILENAME ; seenState = "" ; seenRecheck = "" ; seenLast = "" ; seenCondition = "" ; conditionSeen = 0 ;
	pathDepth = split(FILENAME, pathPart, "/") ;
	if (pathDepth > 1) { seenState = pathPart[pathDepth - 1] ; } ;
	if ($0 == "---") { frontFlag = 1 ; } ;
	next ;
}
frontFlag == 1 && $0 == "---" { frontFlag = 0 ; next ; } ;
frontFlag == 1 && index($0, "recheck-date: ") == 1 { seenRecheck = substr($0, 15) ; next ; } ;
frontFlag == 1 && index($0, "last-round-at: ") == 1 { seenLast = substr($0, 16) ; next ; } ;
frontFlag == 1 && ! conditionSeen && index($0, "condition: ") == 1 { conditionSeen = 1 ; seenCondition = substr($0, 12) ; next ; } ;
END { if (seenPath != "") { dueRow(seenPath, seenState, seenRecheck, seenLast, seenCondition) ; } ; } ;
