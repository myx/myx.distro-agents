#!/usr/bin/env awk

# Markdown-ish text on stdin to a Slack Block Kit JSON array, for `--slack-send-message --format markdown`. Run under LC_ALL=C.
# The grammar and its reasons: MAGIC.md, "sh-lib/slack/AgentsSlackBlocksBuild.awk".

BEGIN {
	for (charCode = 1; charCode <= 31; charCode++) escapeFor[sprintf("%c", charCode)] = sprintf("\\u%04x", charCode)
	blockCount = 0
	blocksOut = "["
	runKind = ""    # "" | "para" | "list" | "table"
	paraLineCount = 0
	listIndent = -1
	listItems = ""  # rich_text_section elements accumulated for the current indent run
	listRun = ""    # rich_text_list elements accumulated for the whole current list run
	inFence = 0     # 0 | 1 -- inside a ``` ... ``` fenced code block
	fenceLineCount = 0
	tableRowCount = 0
	tableSepLine = ""
	## -v mentionMap="name=Uxxx;name2=Uyyy"; a name absent from it stays a literal "@name".
	if (mentionMap != "") {
		mentionPairCount = split(mentionMap, mentionPairs, ";")
		for (pairAt = 1; pairAt <= mentionPairCount; pairAt++) {
			equalsAt = index(mentionPairs[pairAt], "=")
			if (equalsAt > 1) mentionIds[substr(mentionPairs[pairAt], 1, equalsAt - 1)] = substr(mentionPairs[pairAt], equalsAt + 1)
		}
	}
}

function jsonEscapeLine(rawText,   charAt, curChar, textLen, escapedText) {
	escapedText = ""
	textLen = length(rawText)
	for (charAt = 1; charAt <= textLen; charAt++) {
		curChar = substr(rawText, charAt, 1)
		if (curChar == "\\") escapedText = escapedText "\\\\"
		else if (curChar == "\"") escapedText = escapedText "\\\""
		else if (curChar in escapeFor) escapedText = escapedText escapeFor[curChar]
		else escapedText = escapedText curChar
	}
	return escapedText
}

function plainElem(runText) {
	return "{\"type\":\"text\",\"text\":\"" jsonEscapeLine(runText) "\"}"
}

function styledElem(runText, styleName) {
	return "{\"type\":\"text\",\"text\":\"" jsonEscapeLine(runText) "\",\"style\":{\"" styleName "\":true}}"
}

function appendElem(elemList, newElem) {
	return (elemList == "") ? newElem : elemList "," newElem
}

function isSpaceCh(oneChar) {
	return (oneChar == " " || oneChar == "\t")
}

## ASCII punctuation less backtick, apostrophe and double quote: a deliberate departure from CommonMark, never to be "fixed".
function isPunctCh(oneChar) {
	if (oneChar == "" || oneChar == "`" || oneChar == "'" || oneChar == "\"") return 0
	return (index("!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~", oneChar) > 0)
}

function dupCh(oneChar, copyCount,   dupText, copyAt) {
	dupText = ""
	for (copyAt = 0; copyAt < copyCount; copyAt++) dupText = dupText oneChar
	return dupText
}

## Sets every field of the token, so nothing of an earlier line survives at this index.
function addTok(tokenType, tokenText, delimChar, runLength) {
	tokCount++
	tkType[tokCount] = tokenType ; tkText[tokCount] = tokenText ; tkChar[tokCount] = delimChar
	tkLen[tokCount] = runLength ; tkOrigLen[tokCount] = runLength
	tkOpen[tokCount] = 0 ; tkClose[tokCount] = 0 ; tkBold[tokCount] = 0 ; tkItalic[tokCount] = 0
}

function styleElem(runText, isBold, isItalic) {
	if (isBold && isItalic) return "{\"type\":\"text\",\"text\":\"" jsonEscapeLine(runText) "\",\"style\":{\"bold\":true,\"italic\":true}}"
	if (isBold) return styledElem(runText, "bold")
	if (isItalic) return styledElem(runText, "italic")
	return plainElem(runText)
}

## CommonMark's "process emphasis": for each closer, the nearest compatible opener; two delimiters are strong, one is emphasis.
function processEmphasis(   closerAt, openerAt, useLen, tokenAt) {
	closerAt = 1
	while (closerAt <= tokCount) {
		if (tkType[closerAt] != "delim" || !tkClose[closerAt] || tkLen[closerAt] == 0) { closerAt++ ; continue ; }
		openerAt = closerAt - 1
		while (openerAt >= 1) {
			if (tkType[openerAt] == "delim" && tkLen[openerAt] > 0 && tkOpen[openerAt] && tkChar[openerAt] == tkChar[closerAt]) {
				## Rule of 3: where either side can both open and close, summed original lengths divisible by 3 pair only if both are.
				if ((tkClose[openerAt] || tkOpen[closerAt]) \
				    && ((tkOrigLen[openerAt] + tkOrigLen[closerAt]) % 3 == 0) \
				    && !(tkOrigLen[openerAt] % 3 == 0 && tkOrigLen[closerAt] % 3 == 0)) {
					openerAt--
					continue
				}
				break
			}
			openerAt--
		}
		if (openerAt < 1) {
			## A closer with no opener is literal, unless it can also open for a later closer.
			if (!tkOpen[closerAt]) {
				tkType[closerAt] = "text" ; tkText[closerAt] = dupCh(tkChar[closerAt], tkLen[closerAt]) ; tkLen[closerAt] = 0
			}
			closerAt++
			continue
		}
		useLen = (tkLen[openerAt] >= 2 && tkLen[closerAt] >= 2) ? 2 : 1
		## Slack rich_text cannot nest: nested emphasis flattens into one style set.
		for (tokenAt = openerAt + 1; tokenAt < closerAt; tokenAt++) {
			if (useLen == 2) tkBold[tokenAt] = 1 ; else tkItalic[tokenAt] = 1
			if (tkType[tokenAt] == "delim") { tkType[tokenAt] = "text" ; tkText[tokenAt] = dupCh(tkChar[tokenAt], tkLen[tokenAt]) ; tkLen[tokenAt] = 0 ; }
		}
		tkLen[openerAt] -= useLen ; tkLen[closerAt] -= useLen
		if (tkLen[openerAt] == 0) tkType[openerAt] = "used"
		if (tkLen[closerAt] == 0) { tkType[closerAt] = "used" ; closerAt++ ; }
	}
	for (tokenAt = 1; tokenAt <= tokCount; tokenAt++) {
		if (tkType[tokenAt] == "delim") {
			if (tkLen[tokenAt] > 0) { tkType[tokenAt] = "text" ; tkText[tokenAt] = dupCh(tkChar[tokenAt], tkLen[tokenAt]) ; }
			else tkType[tokenAt] = "used"
		}
	}
}

## One raw line to a comma-joined list of rich_text elements. The branch order below is the grammar's precedence.
function parseInlineStyles(lineText,   lineLen, charAt, scanAt, spanAt, curChar, closeIdx, spanText, mentionName,
                                       prevCh, nextCh, beforeSp, beforePu, afterSp, afterPu, leftFlank, rightFlank,
                                       labelEnd, urlEnd, parenDepth, linkLabel, linkTarget,
                                       closeChar, openChar, nestDepth, atSign, domainPart, lastDot,
                                       domainEnd, domainEndOk, tokenAt, outElems, curText, curBold, curItalic,
                                       barAt, caretAt, stampText, formatText, urlText) {
	lineLen = length(lineText)
	tokCount = 0
	charAt = 1
	while (charAt <= lineLen) {
		curChar = substr(lineText, charAt, 1)
		## Backslash escape ahead of everything, over the full punctuation set (isPunctCh's set would leave "\`" unescaped).
		if (curChar == "\\" && charAt < lineLen && index("!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~", substr(lineText, charAt + 1, 1)) > 0) {
			addTok("text", substr(lineText, charAt + 1, 1), "", 0) ; charAt += 2
			continue
		}
		## Code span first: its content is verbatim and never rescanned.
		if (curChar == "`") {
			closeIdx = 0
			scanAt = charAt + 1
			while (scanAt <= lineLen) { if (substr(lineText, scanAt, 1) == "`") { closeIdx = scanAt ; break ; } ; scanAt++ ; }
			spanText = (closeIdx > 0) ? substr(lineText, charAt + 1, closeIdx - charAt - 1) : ""
			if (spanText != "") { addTok("code", spanText, "", 0) ; charAt = closeIdx + 1 ; continue ; }
			addTok("text", curChar, "", 0) ; charAt++
			continue
		}
		## Slack date control sequence (AgentsSlackDate.awk), consumed whole so its "_", "|" and "{" reach no later branch.
		if (curChar == "<" && substr(lineText, charAt, 7) == "<!date^" && match(substr(lineText, charAt), /^<!date\^[0-9]+\^[^|>]+\|[^>]+>/)) {
			addTok("date", substr(lineText, charAt + 7, RLENGTH - 8), "", 0)
			charAt += RLENGTH
			continue
		}
		## Slack's raw mention already carries the id, so it needs no name lookup.
		if (curChar == "<" && match(substr(lineText, charAt), /^<@[UW][A-Z0-9]+>/)) {
			addTok("mention", substr(lineText, charAt + 2, RLENGTH - 3), "", 0)
			charAt += RLENGTH
			continue
		}
		## "@name" to the next space or tab.
		if (curChar == "@") {
			scanAt = charAt + 1
			while (scanAt <= lineLen && !isSpaceCh(substr(lineText, scanAt, 1))) scanAt++
			mentionName = substr(lineText, charAt + 1, scanAt - charAt - 1)
			if (mentionName != "" && (mentionName in mentionIds)) { addTok("mention", mentionIds[mentionName], "", 0) ; charAt = scanAt ; continue ; }
			addTok("text", curChar, "", 0) ; charAt++
			continue
		}
		## "[text](url)", consumed whole so the url's "_" and "*" never open a delimiter run. Parens nest.
		if (curChar == "[") {
			labelEnd = 0
			scanAt = charAt + 1
			while (scanAt <= lineLen) { if (substr(lineText, scanAt, 1) == "]") { labelEnd = scanAt ; break ; } ; scanAt++ ; }
			urlEnd = 0
			if (labelEnd > 0 && substr(lineText, labelEnd + 1, 1) == "(") {
				parenDepth = 1
				scanAt = labelEnd + 2
				while (scanAt <= lineLen) {
					if (substr(lineText, scanAt, 1) == "(") parenDepth++
					else if (substr(lineText, scanAt, 1) == ")") { parenDepth-- ; if (parenDepth == 0) { urlEnd = scanAt ; break ; } ; }
					scanAt++
				}
			}
			linkLabel = (urlEnd > 0) ? substr(lineText, charAt + 1, labelEnd - charAt - 1) : ""
			linkTarget = (urlEnd > 0) ? substr(lineText, labelEnd + 2, urlEnd - labelEnd - 2) : ""
			## Anything malformed, or a url with whitespace, stays literal and never fails the send.
			if (linkLabel != "" && linkTarget != "" && linkTarget !~ /[ \t]/) {
				addTok("link", linkLabel, "", 0)
				tkUrl[tokCount] = linkTarget
				charAt = urlEnd + 1
				continue
			}
			addTok("text", curChar, "", 0) ; charAt++
			continue
		}
		## Bare URL or address: to the next space, less trailing punctuation and an unmatched closing bracket. URL is tested first.
		if (charAt == 1 || index("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789", substr(lineText, charAt - 1, 1)) == 0) {
			scanAt = charAt
			while (scanAt <= lineLen && !isSpaceCh(substr(lineText, scanAt, 1))) scanAt++
			spanText = substr(lineText, charAt, scanAt - charAt)
			while (length(spanText) > 0 && index(".,:!?'\"", substr(spanText, length(spanText), 1)) > 0) spanText = substr(spanText, 1, length(spanText) - 1)
			closeChar = (length(spanText) > 0) ? substr(spanText, length(spanText), 1) : ""
			if (closeChar == ")" || closeChar == "]") {
				openChar = (closeChar == ")") ? "(" : "["
				nestDepth = 0
				for (spanAt = 1; spanAt < length(spanText); spanAt++) {
					if (substr(spanText, spanAt, 1) == openChar) nestDepth++
					else if (substr(spanText, spanAt, 1) == closeChar) nestDepth--
				}
				if (nestDepth <= 0) spanText = substr(spanText, 1, length(spanText) - 1)
			}
			if (substr(spanText, 1, 7) == "http://" || substr(spanText, 1, 8) == "https://") {
				addTok("link", spanText, "", 0) ; tkUrl[tokCount] = spanText
				charAt += length(spanText)
				continue
			}
			atSign = index(spanText, "@")
			if (atSign > 1 && atSign < length(spanText) && substr(spanText, 1, 7) != "mailto:") {
				domainPart = substr(spanText, atSign + 1)
				lastDot = 0
				for (spanAt = length(domainPart); spanAt >= 1; spanAt--) {
					if (substr(domainPart, spanAt, 1) == ".") { lastDot = spanAt ; break ; }
				}
				domainEnd = (lastDot > 0) ? substr(domainPart, lastDot + 1) : ""
				domainEndOk = (domainEnd != "")
				for (spanAt = 1; domainEndOk && spanAt <= length(domainEnd); spanAt++) {
					if (index("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", substr(domainEnd, spanAt, 1)) == 0) domainEndOk = 0
				}
				if (domainEndOk) {
					addTok("text", spanText, "", 0) ; tkBold[tokCount] = 1
					charAt += length(spanText)
					continue
				}
			}
		}
		if (curChar == "*" || curChar == "_") {
			scanAt = charAt
			while (scanAt <= lineLen && substr(lineText, scanAt, 1) == curChar) scanAt++
			prevCh = (charAt == 1) ? "" : substr(lineText, charAt - 1, 1)
			nextCh = (scanAt > lineLen) ? "" : substr(lineText, scanAt, 1)
			## The beginning and the end of the line count as whitespace.
			beforeSp = (prevCh == "" || isSpaceCh(prevCh))
			afterSp  = (nextCh == "" || isSpaceCh(nextCh))
			beforePu = isPunctCh(prevCh)
			afterPu  = isPunctCh(nextCh)
			## CommonMark's left- and right-flanking predicates.
			leftFlank = (!afterSp && (!afterPu || (beforeSp || beforePu)))
			rightFlank = (!beforeSp && (!beforePu || (afterSp || afterPu)))
			addTok("delim", "", curChar, scanAt - charAt)
			if (curChar == "*") {
				tkOpen[tokCount] = leftFlank ; tkClose[tokCount] = rightFlank
			} else {
				## "_" is stricter, so intra-word underscores never emphasise.
				tkOpen[tokCount]  = (leftFlank && (!rightFlank || beforePu))
				tkClose[tokCount] = (rightFlank && (!leftFlank || afterPu))
			}
			charAt = scanAt
			continue
		}
		addTok("text", curChar, "", 0)
		charAt++
	}
	processEmphasis()

	## Mention, link and date are structured elements: an escape form inside rich_text stays inert text.
	outElems = "" ; curText = "" ; curBold = 0 ; curItalic = 0
	for (tokenAt = 1; tokenAt <= tokCount; tokenAt++) {
		if (tkType[tokenAt] == "used") continue
		if (tkType[tokenAt] == "text") {
			if (curText != "" && (tkBold[tokenAt] != curBold || tkItalic[tokenAt] != curItalic)) {
				outElems = appendElem(outElems, styleElem(curText, curBold, curItalic)) ; curText = ""
			}
			curBold = tkBold[tokenAt] ; curItalic = tkItalic[tokenAt] ; curText = curText tkText[tokenAt]
			continue
		}
		if (curText != "") { outElems = appendElem(outElems, styleElem(curText, curBold, curItalic)) ; curText = "" ; }
		if (tkType[tokenAt] == "code") outElems = appendElem(outElems, styledElem(tkText[tokenAt], "code"))
		else if (tkType[tokenAt] == "mention") outElems = appendElem(outElems, "{\"type\":\"user\",\"user_id\":\"" jsonEscapeLine(tkText[tokenAt]) "\"}")
		else if (tkType[tokenAt] == "link") outElems = appendElem(outElems, "{\"type\":\"link\",\"url\":\"" jsonEscapeLine(tkUrl[tokenAt]) "\",\"text\":\"" jsonEscapeLine(tkText[tokenAt]) "\"}")
		else if (tkType[tokenAt] == "date") {
			## The inside of the control sequence: `<epoch>^<token string>[^<link>]|<fallback>`.
			barAt = index(tkText[tokenAt], "|")
			formatText = substr(tkText[tokenAt], 1, barAt - 1)
			caretAt = index(formatText, "^")
			stampText = substr(formatText, 1, caretAt - 1)
			formatText = substr(formatText, caretAt + 1)
			urlText = ""
			caretAt = index(formatText, "^")
			if (caretAt > 0) { urlText = substr(formatText, caretAt + 1) ; formatText = substr(formatText, 1, caretAt - 1) ; }
			outElems = appendElem(outElems, "{\"type\":\"date\",\"timestamp\":" sprintf("%d", stampText + 0) ",\"format\":\"" jsonEscapeLine(formatText) "\"" (urlText != "" ? ",\"url\":\"" jsonEscapeLine(urlText) "\"" : "") ",\"fallback\":\"" jsonEscapeLine(substr(tkText[tokenAt], barAt + 1)) "\"}")
		}
	}
	if (curText != "") outElems = appendElem(outElems, styleElem(curText, curBold, curItalic))
	return outElems
}

function emitBlock(blockJson) {
	if (blockCount > 0) blocksOut = blocksOut ","
	blocksOut = blocksOut blockJson
	blockCount++
}

## The same-indent bullet run becomes one rich_text_list: on an indent change and at the end of the list.
function closeListIndentRun() {
	if (listItems == "") return
	if (listRun != "") listRun = listRun ","
	listRun = listRun "{\"type\":\"rich_text_list\",\"style\":\"bullet\",\"indent\":" listIndent ",\"elements\":[" listItems "]}"
	listItems = ""
}

function flushPara(    lineAt, paraElems) {
	if (paraLineCount == 0) return
	paraElems = ""
	for (lineAt = 1; lineAt <= paraLineCount; lineAt++) {
		if (lineAt > 1) paraElems = paraElems ",{\"type\":\"text\",\"text\":\"\\n\"}"
		paraElems = appendElem(paraElems, parseInlineStyles(paraLines[lineAt]))
		delete paraLines[lineAt]
	}
	emitBlock("{\"type\":\"rich_text\",\"elements\":[{\"type\":\"rich_text_section\",\"elements\":[" paraElems "]}]}")
	paraLineCount = 0
}

## Fence lines are verbatim; an empty fence emits nothing.
function flushFence(    lineAt, fenceElems) {
	if (fenceLineCount == 0) return
	fenceElems = ""
	for (lineAt = 1; lineAt <= fenceLineCount; lineAt++) {
		if (lineAt > 1) fenceElems = appendElem(fenceElems, "{\"type\":\"text\",\"text\":\"\\n\"}")
		if (fenceLines[lineAt] != "") fenceElems = appendElem(fenceElems, plainElem(fenceLines[lineAt]))
		delete fenceLines[lineAt]
	}
	fenceLineCount = 0
	if (fenceElems == "") return
	emitBlock("{\"type\":\"rich_text\",\"elements\":[{\"type\":\"rich_text_preformatted\",\"elements\":[" fenceElems "]}]}")
}

## Fills cellList[1..n] and returns n. As GFM: splits on a pipe even inside a code span, and "\|" is consumed here.
function splitRowCells(rowText, cellList,   charAt, rowLen, curChar, cellText, cellCount, cellAt) {
	cellCount = 0
	if (substr(rowText, 1, 1) == "|") rowText = substr(rowText, 2)
	cellText = ""
	rowLen = length(rowText)
	for (charAt = 1; charAt <= rowLen; charAt++) {
		curChar = substr(rowText, charAt, 1)
		if (curChar == "\\" && charAt < rowLen) {
			cellText = cellText ((substr(rowText, charAt + 1, 1) == "|") ? "|" : curChar substr(rowText, charAt + 1, 1))
			charAt++
			continue ;
		}
		if (curChar == "|") { cellList[++cellCount] = cellText ; cellText = "" ; continue ; }
		cellText = cellText curChar
	}
	cellList[++cellCount] = cellText
	## A trailing "|" leaves one empty field behind it: punctuation, not a cell.
	if (cellCount > 1 && cellList[cellCount] == "") cellCount--
	for (cellAt = 1; cellAt <= cellCount; cellAt++) {
		sub(/^[ \t]+/, "", cellList[cellAt])
		sub(/[ \t]+$/, "", cellList[cellAt])
	}
	return cellCount
}

## Cells are rich_text so styles work in them. Ragged rows are padded to the widest, never cut.
function flushTable(    rowAt, cellAt, cellCount, colCount, rowCell, rowsJson, cellsJson, cellElems, alignJson, alignName) {
	if (tableRowCount == 0) return
	colCount = 0
	for (rowAt = 1; rowAt <= tableRowCount; rowAt++) {
		cellCount = splitRowCells(tableRows[rowAt], rowCell)
		if (cellCount > colCount) colCount = cellCount
	}
	cellCount = splitRowCells(tableSepLine, rowCell)
	alignJson = ""
	for (cellAt = 1; cellAt <= colCount; cellAt++) {
		alignName = "left"
		if (cellAt <= cellCount && rowCell[cellAt] ~ /^:-+:$/) alignName = "center"
		else if (cellAt <= cellCount && rowCell[cellAt] ~ /^-+:$/) alignName = "right"
		alignJson = appendElem(alignJson, "{\"align\":\"" alignName "\",\"is_wrapped\":true}")
	}
	rowsJson = ""
	for (rowAt = 1; rowAt <= tableRowCount; rowAt++) {
		cellCount = splitRowCells(tableRows[rowAt], rowCell)
		cellsJson = ""
		for (cellAt = 1; cellAt <= colCount; cellAt++) {
			cellElems = (cellAt <= cellCount) ? parseInlineStyles(rowCell[cellAt]) : ""
			## Slack rejects a childless "elements" array.
			if (cellElems == "") cellElems = "{\"type\":\"text\",\"text\":\" \"}"
			cellsJson = appendElem(cellsJson, "{\"type\":\"rich_text\",\"elements\":[{\"type\":\"rich_text_section\",\"elements\":[" cellElems "]}]}")
		}
		rowsJson = appendElem(rowsJson, "[" cellsJson "]")
	}
	tableRowCount = 0
	emitBlock("{\"type\":\"table\",\"column_settings\":[" alignJson "],\"rows\":[" rowsJson "]}")
}

function flushRun() {
	if (runKind == "para") flushPara()
	else if (runKind == "table") flushTable()
	else if (runKind == "list") {
		closeListIndentRun()
		if (listRun != "") {
			emitBlock("{\"type\":\"rich_text\",\"elements\":[" listRun "]}")
			listRun = ""
			listIndent = -1
		}
	}
	runKind = ""
}

{
	## A line starting with three backticks toggles the fence. Before the blank-line test: a blank line in a fence is code.
	if (substr($0, 1, 3) == "```") {
		if (inFence) { flushFence(); inFence = 0; }
		else { flushRun(); inFence = 1; fenceLineCount = 0; }
		next
	}

	if (inFence) {
		fenceLines[++fenceLineCount] = $0
		next
	}

	if ($0 == "") {
		flushRun()
		next
	}

	if (runKind == "table" && substr($0, 1, 1) == "|") {
		tableRows[++tableRowCount] = $0
		next
	}

	## A table is known by its "|---|:--:|" line, looking back at the pipe row ending the open paragraph.
	if (runKind == "para" && paraLineCount > 0 && substr(paraLines[paraLineCount], 1, 1) == "|" && substr($0, 1, 1) == "|") {
		sepCellCount = splitRowCells($0, sepCells)
		dashCellCount = 0
		for (sepAt = 1; sepAt <= sepCellCount; sepAt++) if (sepCells[sepAt] ~ /^:?-+:?$/) dashCellCount++
		if (dashCellCount == sepCellCount) {
			tableRowCount = 0
			tableRows[++tableRowCount] = paraLines[paraLineCount--]
			flushPara()
			runKind = "table"
			tableSepLine = $0
			next
		}
	}

	if (substr($0, 1, 2) == "# ") {
		flushRun()
		if (length($0) > 2) emitBlock("{\"type\":\"header\",\"text\":{\"type\":\"plain_text\",\"text\":\"" jsonEscapeLine(substr($0, 3)) "\",\"emoji\":true}}")
		next
	}

	## "##" and deeper has no Block Kit header level: a bold paragraph line.
	if (match($0, /^##+ /)) {
		$0 = "**" substr($0, RSTART + RLENGTH) "**"
	}

	## Bullets at exactly 0, 2 or 4 leading spaces; deeper is paragraph text.
	bulletIndent = -1
	bulletText = ""
	if (substr($0, 1, 2) == "- ") { bulletIndent = 0; bulletText = substr($0, 3) ; }
	else if (substr($0, 1, 4) == "  - ") { bulletIndent = 1; bulletText = substr($0, 5) ; }
	else if (substr($0, 1, 6) == "    - ") { bulletIndent = 2; bulletText = substr($0, 7) ; }

	if (bulletIndent >= 0) {
		if (runKind != "list") { flushRun(); runKind = "list" ; }
		if (bulletIndent != listIndent) {
			closeListIndentRun()
			listIndent = bulletIndent
		}
		bulletElems = parseInlineStyles(bulletText)
		if (bulletElems != "") listItems = appendElem(listItems, "{\"type\":\"rich_text_section\",\"elements\":[" bulletElems "]}")
		next
	}

	## Kept raw: flushPara() parses each line and joins them.
	if (runKind != "para") { flushRun(); runKind = "para" ; }
	paraLines[++paraLineCount] = $0
}

END {
	## An unterminated fence keeps its lines.
	if (inFence) flushFence()
	flushRun()
	blocksOut = blocksOut "]"
	print blocksOut
}
