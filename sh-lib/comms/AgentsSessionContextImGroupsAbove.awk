#!/usr/bin/env awk
## How many conversations already read rank strictly above a thread whose latest reply is `estTs`. Needs AgentsSessionContextTsKey.awk loaded before it, with -f.
function trimText(rawText) { gsub(/^[ \t]+|[ \t\r]+$/, "", rawText) ; return rawText ; }
function flushBlock(   groupName) {
	if (!inBlock) return
	groupName = (curSource == "" ? "(source unstated)" : curSource)
	if (curKey == "") groupNewest[groupName] = "~"
	else if (groupNewest[groupName] != "~" && curKey > groupNewest[groupName]) groupNewest[groupName] = curKey
	inBlock = 0
}
/^## / { flushBlock() ; isDropping = ($0 in headSeen) ; headSeen[$0] = 1 ; inBlock = !isDropping ; curKey = "" ; curSource = "" ; next ; }
isDropping { next ; }
/^ts:/     { if (inBlock && curKey == "")    curKey    = tsKey(substr($0, index($0, ":") + 1)) ; }
/^source:/ { if (inBlock && curSource == "") curSource = trimText(substr($0, index($0, ":") + 1)) ; }
END {
	flushBlock()
	estKey = tsKey(estTs)
	aboveCount = 0
	if (estKey != "") for (groupName in groupNewest) if (groupNewest[groupName] > estKey) aboveCount++
	print aboveCount
}
