#!/usr/bin/env awk
## The rows of one Trello `boards/<id>?lists=open&cards=open` body: stdin the body, stdout one
## TAB-separated row per list and per card -- `BOARD <board-id>`, then each list's `LIST <list-id> <name>`
## followed by that list's own `CARD <list-id> <card-id> <name>` rows. -v boardId names the board asked
## for. A card is joined to its list by the list id the card itself names, so the two arrays may arrive
## in either order and no card is lost to the order the API chose. A name's backslash, TAB, CR and LF are
## escaped as jfRecordLeaf in AgentsHarnessJsonField.awk escapes them, so one row stays one line.
## Nothing is printed unless the whole body parsed and carried BOTH arrays: a list that was not read is
## UNKNOWN, never an empty board. A card naming a list the board did not return still prints, and its
## list is named on stderr once. LC_ALL=C.
## The walk is the package's one JSON reader: the body goes into its chunk table line by line (jfDocLine)
## and is consumed once (jfDocConsume), so no string grows one byte at a time.
BEGIN {
	jfLibrary = 1
	jfDocReset()
	rowListsSeen = 0
	rowCardsSeen = 0
	rowListN = 0
	rowCardN = 0
	rowListId = ""
	rowListName = ""
	rowCardId = ""
	rowCardName = ""
	rowCardList = ""
}
{
	jfDocLine($0)
}
function rowEscaped(rowText) {
	gsub(/\\/, "\\\\", rowText)
	gsub(/\t/, "\\t", rowText)
	gsub(/\r/, "\\r", rowText)
	gsub(/\n/, "\\n", rowText)
	return rowText
}
function jfNodeHook(nodePath, nodeType, nodeValue, fromPos, toPos,   rowDepth) {
	rowDepth = split(nodePath, rowPathPart, ".")
	if (rowDepth < 1) return
	if (rowPathPart[1] == "lists") {
		if (rowDepth == 1) {
			if (nodeType == "[") rowListsSeen = 1
			return
		}
		if (rowPathPart[2] !~ /^[0-9]+$/) return
		if (rowDepth == 2) {
			## A list's own `{` closes the list before it: what was gathered is one list, and the
			## next one starts from nothing.
			if (nodeType == "{" && rowListId != "") {
				rowListN++
				rowListOrder[rowListN] = rowListId
				rowListNameAt[rowListId] = rowEscaped(rowListName)
				rowListId = ""
				rowListName = ""
			}
			return
		}
		if (rowDepth != 3) return
		if (rowPathPart[3] == "id") rowListId = nodeValue
		else if (rowPathPart[3] == "name") rowListName = nodeValue
		return
	}
	if (rowPathPart[1] != "cards") return
	if (rowDepth == 1) {
		if (nodeType == "[") rowCardsSeen = 1
		return
	}
	if (rowPathPart[2] !~ /^[0-9]+$/) return
	if (rowDepth == 2) {
		## As a list's is: a card's own `{` closes the card before it, and its list id puts it on
		## the one index that joins cards to lists, so printing a list walks only its own cards.
		if (nodeType == "{" && rowCardId != "") {
			rowCardN++
			rowCardRow[rowCardN] = "CARD\t" rowCardList "\t" rowCardId "\t" rowEscaped(rowCardName) "\n"
			rowCardIdxAt[rowCardList] = rowCardIdxAt[rowCardList] (rowCardIdxAt[rowCardList] == "" ? "" : " ") rowCardN
			rowCardId = ""
			rowCardName = ""
			rowCardList = ""
		}
		return
	}
	if (rowDepth != 3) return
	if (rowPathPart[3] == "id") rowCardId = nodeValue
	else if (rowPathPart[3] == "name") rowCardName = nodeValue
	else if (rowPathPart[3] == "idList") rowCardList = nodeValue
}
END {
	rowRc = jfDocConsume()
	if (rowRc == 1) {
		printf("⛔ ERROR: --trello-board-read: the boards/%s body is not one JSON object -- an empty read, an error page, or a diagnostic captured in place of a body, so the board is UNKNOWN, not empty\n", boardId) > "/dev/stderr"
		exit 1
	}
	if (rowRc == 2) {
		printf("⛔ ERROR: --trello-board-read: the boards/%s body did not parse as one complete JSON object -- a truncated body or trailing garbage, so whether the board holds any list is UNKNOWN, not empty\n", boardId) > "/dev/stderr"
		exit 1
	}
	if (!rowListsSeen || !rowCardsSeen) {
		printf("⛔ ERROR: --trello-board-read: this boards/%s response carried no `%s` array, so the board's own state is UNKNOWN, not empty. A board holding no list or no card answers a real, empty []\n", boardId, (rowListsSeen ? "cards" : "lists")) > "/dev/stderr"
		exit 3
	}
	printf("BOARD\t%s\n", boardId)
	for (rowAt = 1 ; rowAt <= rowListN ; rowAt++) {
		printf("LIST\t%s\t%s\n", rowListOrder[rowAt], rowListNameAt[rowListOrder[rowAt]])
		rowHeldN = split(rowCardIdxAt[rowListOrder[rowAt]], rowHeldAt, " ")
		for (rowHeld = 1 ; rowHeld <= rowHeldN ; rowHeld++) printf("%s", rowCardRow[rowHeldAt[rowHeld]])
	}
	for (rowCardIdKey in rowCardIdxAt) {
		if (rowCardIdKey in rowListNameAt) continue
		if (!(rowCardIdKey in rowOrphanNamed)) {
			rowOrphanNamed[rowCardIdKey] = 1
			printf("# --trello-board-read: list %s is not among the board's own lists read here, so its name is UNKNOWN -- the cards below sit on it\n", rowCardIdKey) > "/dev/stderr"
		}
		rowHeldN = split(rowCardIdxAt[rowCardIdKey], rowHeldAt, " ")
		for (rowHeld = 1 ; rowHeld <= rowHeldN ; rowHeld++) printf("%s", rowCardRow[rowHeldAt[rowHeld]])
	}
}
