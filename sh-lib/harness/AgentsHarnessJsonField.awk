#!/usr/bin/env awk

# THE JSON reader of this package: one linear walk behind every mode, dialect and library entry. LC_ALL=C is required, every offset is a byte offset.
# Field mode (default): the decoded scalar at `-v jsonPath=a.0.b`, plus `<path>.__count` for an array. rc 0 found, 3 absent (`-v optionalFlag=1` hushes the note), 1 not a parseable JSON object, 2 usage. `-v sentinelFlag=1` prints `<value>X` so trailing newlines survive `$( )`. A duplicate path reports its first value.
# `-v readMode=raw` prints the value at `jsonPath` as its source bytes, `-v readMode=keys` the child key names of that object, `-v readMode=records -v arrayPath=<path> -v wantCsv=<csv>` one TAB row per element of that array.
# `-v jsonDialect=slack|atlassian` is the lax grammar those readers parse with (malformed \u decodes, `:` unchecked, no `__count`). slack: top-level `ok` required, one page per input line, cells' TAB/CR/LF to spaces. atlassian: `-v rawList=` reads containers as balanced source bytes, cells escaped.
# Library (`jfLibrary = 1` in a later -f file's BEGIN): jfParseText(text) fills jfLeaf[path] and jfLeafSeen[path]; jfSliceText(text, slicePath, sliceMode) sets jfSliceValue; jfWalkText(text) fills jfNodeN and jfNodePath/Type/Value/From/To[i] in document order (type s n t f z { [); jfConsumeText(text) hands each node to the consumer's jfNodeHook(path, type, value, fromPos, toPos) and stores nothing; jfNodeRaw(i) is a node's source.
# Linear on purpose: substr(), index() and length() cost the whole string they are given, so the input is a table of chunks of at most jfChunkCap bytes and a value is built only where its path can still match.

BEGIN {
	jfWant = jsonPath
	jfMode = readMode
	jfDialect = jsonDialect
	jfChunkCap = 256
	jfCollectAll = 0
	jfOrdered = 0
	jfLax = (jsonDialect == "slack" || jsonDialect == "atlassian")
	jfCounts = !jfLax
	jfNeedOk = (jsonDialect == "slack" && readMode == "")
	jfSliceGrammar = (readMode == "raw" || readMode == "keys")
	jfSliceRawOn = (readMode == "raw")
	jfKeysOn = (readMode == "keys")
	jfRecords = (readMode == "records")
	jfBalancedOn = (jsonDialect == "atlassian" && ((readMode == "" && rawList == "1") || (jfRecords && rawList != "")))
	jfAllLive = jfRecords
	jfReset()
	if (jfRecords) jfRecordsInit()
}

function jfReset() {
	delete jfK
	delete jfCs
	jfM = 0
	jfTotal = 0
	jfCs[1] = 1
	jfKc = 1
	jfHi = 0
	jfPos = 1
	jfLineSeen = 0
	jfFoundCount = 0
	jfFoundValue = ""
	jfStructErr = 0
	jfOkSeen = 0
}

## Adds text to the end of the chunk table, halving until each chunk fits.
function jfAppend(addText, addLen,   halfLen) {
	if (addLen <= 0) return
	if (addLen <= jfChunkCap) {
		jfM++
		jfK[jfM] = addText
		jfCs[jfM] = jfTotal + 1
		jfTotal += addLen
		jfCs[jfM + 1] = jfTotal + 1
		return
	}
	halfLen = int(addLen / 2)
	jfAppend(substr(addText, 1, halfLen), halfLen)
	jfAppend(substr(addText, halfLen + 1), addLen - halfLen)
}

## The walk only moves forward, so the current chunk does too; its text and bounds sit in scalars because an array subscript is formatted to a string on every access.
function jfSeek() {
	if (jfPos < jfHi) return
	while (jfKc <= jfM && jfPos >= jfCs[jfKc + 1]) jfKc++
	jfLoad()
}

function jfLoad() {
	if (jfKc > jfM) {
		jfLo = jfTotal + 1
		jfHi = 1e18
		jfText = ""
	} else {
		jfLo = jfCs[jfKc]
		jfHi = jfCs[jfKc + 1]
		jfText = jfK[jfKc]
	}
}

function jfCur() {
	if (jfPos >= jfHi) jfSeek()
	return substr(jfText, jfPos - jfLo + 1, 1)
}

## One byte at or ahead of the walk, without moving it; "" past the end.
function jfPeek(atPos,   chunkAt) {
	if (atPos < jfHi) return substr(jfText, atPos - jfLo + 1, 1)
	chunkAt = jfKc
	while (chunkAt <= jfM && atPos >= jfCs[chunkAt + 1]) chunkAt++
	if (chunkAt > jfM) return ""
	return substr(jfK[chunkAt], atPos - jfCs[chunkAt] + 1, 1)
}

## What is left of the current chunk from the walk on. Call jfSeek() first.
function jfRest(   restOff) {
	restOff = jfPos - jfLo + 1
	return (restOff == 1) ? jfText : substr(jfText, restOff)
}

## Parts joined pairwise, so neither many short pieces nor one long one copy the result over and over.
function jfJoin(joinPart, joinCount,   joinAt) {
	if (joinCount == 0) return ""
	while (joinCount > 1) {
		for (joinAt = 1; 2 * joinAt <= joinCount; joinAt++) joinPart[joinAt] = joinPart[2 * joinAt - 1] joinPart[2 * joinAt]
		if (joinCount % 2) joinPart[joinAt] = joinPart[joinCount]
		joinCount = int((joinCount + 1) / 2)
	}
	return joinPart[1]
}

## A value is assembled in parts of about 1 KiB.
function jfBufReset() {
	jfBufAcc = ""
	jfBufN = 0
}

function jfBufAdd(bufText) {
	jfBufAcc = jfBufAcc bufText
	if (length(jfBufAcc) > 1024) {
		jfBufN++
		jfBufPart[jfBufN] = jfBufAcc
		jfBufAcc = ""
	}
}

function jfBufJoin() {
	if (jfBufN == 0) return jfBufAcc
	jfBufN++
	jfBufPart[jfBufN] = jfBufAcc
	jfBufAcc = jfJoin(jfBufPart, jfBufN)
	jfBufN = 0
	return jfBufAcc
}

## The source bytes [fromPos, toPos) -- clamped to the input, as substr() was.
function jfSlice(fromPos, toPos,   chunkAt, lowAt, highAt, cutFrom, cutTo, sliceN) {
	if (toPos > jfTotal + 1) toPos = jfTotal + 1
	if (fromPos < 1) fromPos = 1
	if (fromPos >= toPos) return ""
	lowAt = 1
	highAt = jfM
	while (lowAt < highAt) {
		chunkAt = int((lowAt + highAt + 1) / 2)
		if (jfCs[chunkAt] <= fromPos) lowAt = chunkAt
		else highAt = chunkAt - 1
	}
	sliceN = 0
	for (chunkAt = lowAt; chunkAt <= jfM && jfCs[chunkAt] < toPos; chunkAt++) {
		cutFrom = (fromPos > jfCs[chunkAt]) ? fromPos : jfCs[chunkAt]
		cutTo = (toPos < jfCs[chunkAt + 1]) ? toPos : jfCs[chunkAt + 1]
		jfSlicePart[++sliceN] = substr(jfK[chunkAt], cutFrom - jfCs[chunkAt] + 1, cutTo - cutFrom)
	}
	return jfJoin(jfSlicePart, sliceN)
}

function jfSkipWs(   restText, curChar) {
	## Most calls land on a non-blank byte, and answering those needs no copy.
	curChar = jfCur()
	if (curChar != " " && curChar != "\t" && curChar != "\n" && curChar != "\r") return
	while (1) {
		jfSeek()
		if (jfKc > jfM) return
		restText = jfRest()
		if (!match(restText, /^[ \t\n\r]+/)) return
		jfPos += RLENGTH
		if (RLENGTH < length(restText)) return
	}
}

## Strict: -1 unless exactly four hex digits (a negative code point renders differently on each awk); lax: every digit counts, a non-hex one as -1.
function jfHex2Dec(hexText,   hexIndex, hexVal, hexAcc) {
	if (length(hexText) != 4 && !jfLax) return -1
	hexAcc = 0
	for (hexIndex = 1; hexIndex <= length(hexText); hexIndex++) {
		hexVal = index("0123456789abcdef", tolower(substr(hexText, hexIndex, 1))) - 1
		if (hexVal < 0 && !jfLax) return -1
		hexAcc = hexAcc * 16 + hexVal
	}
	return hexAcc
}

function jfUtf8Enc(codePoint,   byteOne, byteTwo, byteThree, byteFour) {
	if (codePoint < 128) {
		return sprintf("%c", codePoint)
	} else if (codePoint < 2048) {
		byteOne = 192 + int(codePoint / 64)
		byteTwo = 128 + (codePoint % 64)
		return sprintf("%c%c", byteOne, byteTwo)
	} else if (codePoint < 65536) {
		byteOne = 224 + int(codePoint / 4096)
		byteTwo = 128 + int(codePoint / 64) % 64
		byteThree = 128 + (codePoint % 64)
		return sprintf("%c%c%c", byteOne, byteTwo, byteThree)
	} else {
		byteOne = 240 + int(codePoint / 262144)
		byteTwo = 128 + int(codePoint / 4096) % 64
		byteThree = 128 + int(codePoint / 64) % 64
		byteFour = 128 + (codePoint % 64)
		return sprintf("%c%c%c%c", byteOne, byteTwo, byteThree, byteFour)
	}
}

## Advances past one string, its first byte skipped unseen, leaving its text in jfStr when isBuilt: decoded, or in the slice grammar its source bytes unchecked.
function jfParseString(isBuilt,   restText, quoteAt, slashAt, escAt, escChar, hexText, codeVal, hexTwo, codeTwo) {
	jfPos++
	jfStr = ""
	if (isBuilt) jfBufReset()
	while (1) {
		jfSeek()
		if (jfKc > jfM) {
			if (isBuilt) jfStr = jfBufJoin()
			jfStructErr = 1
			return
		}
		restText = jfRest()
		quoteAt = index(restText, "\"")
		slashAt = index(restText, "\\")
		if (quoteAt == 0 && slashAt == 0) {
			if (isBuilt) jfBufAdd(restText)
			jfPos += length(restText)
			continue
		}
		if (slashAt == 0 || (quoteAt > 0 && quoteAt < slashAt)) {
			if (isBuilt) {
				if (quoteAt > 1) jfBufAdd(substr(restText, 1, quoteAt - 1))
				jfStr = jfBufJoin()
			}
			jfPos += quoteAt
			return
		}
		if (isBuilt && slashAt > 1) jfBufAdd(substr(restText, 1, slashAt - 1))
		escAt = jfPos + slashAt - 1
		escChar = jfPeek(escAt + 1)
		jfPos = escAt + 2
		if (jfSliceGrammar) {
			if (isBuilt) jfBufAdd("\\" escChar)
		} else if (escChar == "u") {
			hexText = jfPeek(escAt + 2) jfPeek(escAt + 3) jfPeek(escAt + 4) jfPeek(escAt + 5)
			codeVal = jfHex2Dec(hexText)
			## Malformed \u: rejected rather than rendered as an awk-dependent byte.
			if (codeVal < 0 && !jfLax) { jfStructErr = 1 ; return ; }
			jfPos = escAt + 6
			if (codeVal >= 55296 && codeVal <= 56319 && (jfPeek(escAt + 6) jfPeek(escAt + 7)) == "\\u") {
				hexTwo = jfPeek(escAt + 8) jfPeek(escAt + 9) jfPeek(escAt + 10) jfPeek(escAt + 11)
				codeTwo = jfHex2Dec(hexTwo)
				if (codeTwo >= 56320 && codeTwo <= 57343) {
					if (isBuilt) jfBufAdd(jfUtf8Enc(65536 + (codeVal - 55296) * 1024 + (codeTwo - 56320)))
					jfPos = escAt + 12
				} else if (isBuilt) {
					jfBufAdd(jfUtf8Enc(codeVal))
				}
			} else if (isBuilt) {
				jfBufAdd(jfUtf8Enc(codeVal))
			}
		} else if (isBuilt) {
			if (escChar == "b") jfBufAdd("\b")
			else if (escChar == "f") jfBufAdd("\f")
			else if (escChar == "n") jfBufAdd("\n")
			else if (escChar == "r") jfBufAdd("\r")
			else if (escChar == "t") jfBufAdd("\t")
			else jfBufAdd(escChar)
		}
	}
}

## One leaf, to whichever consumer this run has.
function jfEmit(leafPath, leafValue, leafType, fromPos) {
	if (jfSliceGrammar) return
	if (jfOrdered) { jfNodeAdd(leafPath, leafType, leafValue, fromPos) ; return ; }
	if (jfRecords) { jfRecordLeaf(leafPath, leafValue) ; return ; }
	if (jfCollectAll) {
		if (!(leafPath in jfLeafSeen)) {
			jfLeafSeen[leafPath] = 1
			jfLeaf[leafPath] = leafValue
		}
		return
	}
	if (jfNeedOk && leafPath == "ok") jfOkSeen = 1
	if (leafPath != jfWant) return
	if (jfFoundCount == 0) jfFoundValue = leafValue
	jfFoundCount++
}

## A consumer holds no node: one call and it is done, and the node's source bytes are jfSlice(fromPos, jfPos) while the call runs.
function jfNodeAdd(nodePath, nodeType, nodeValue, fromPos) {
	if (jfOn) { jfNodeHook(nodePath, nodeType, nodeValue, fromPos, jfPos) ; return ; }
	jfNodeN++
	jfNodePath[jfNodeN] = nodePath
	jfNodeType[jfNodeN] = nodeType
	jfNodeValue[jfNodeN] = nodeValue
	jfNodeFrom[jfNodeN] = fromPos
	jfNodeTo[jfNodeN] = jfPos
}

function jfContainerDone(nodePath, nodeType, itemCount, fromPos) {
	if (jfOrdered) jfNodeAdd(nodePath, nodeType, itemCount, fromPos)
	else if (nodeType == "[" && jfCounts) jfEmit(nodePath ".__count", itemCount, "n", fromPos)
}

## Whether anything at or under childPath can still be the path asked for; only an empty path has descendants not starting with its own text plus a dot.
function jfLive(childPath) {
	return jfAllLive || childPath == "" || childPath == jfWant || index(jfWant, childPath ".") == 1 || (jfNeedOk && childPath == "ok")
}

## Atlassian raw capture: past one bracket-balanced {...} or [...], strings skipped whole so a bracket inside one never counts.
function jfSkipBalanced(   nestDepth, restText, curChar) {
	nestDepth = 0
	while (1) {
		jfSeek()
		if (jfKc > jfM) break
		restText = jfRest()
		if (!match(restText, /[][{}"]/)) { jfPos += length(restText) ; continue ; }
		jfPos += RSTART - 1
		curChar = substr(restText, RSTART, 1)
		if (curChar == "\"") { jfParseString(0) ; continue ; }
		jfPos++
		if (curChar == "{" || curChar == "[") nestDepth++
		else if (--nestDepth <= 0) return
	}
	jfStructErr = 1
}

function jfParseValue(nodePath, isLive,   curChar, startPos, restText) {
	jfSkipWs()
	startPos = jfPos
	curChar = jfCur()
	if (jfRecords && curChar == "[" && nodePath == jfRecArray) jfArraySeen = 1
	if (jfBalancedOn && isLive && (curChar == "{" || curChar == "[") && (jfRecords ? (jfRecFieldAt(nodePath) in jfRecRawAt) : nodePath == jfWant)) {
		jfSkipBalanced()
		jfEmit(nodePath, jfSlice(startPos, jfPos), "r", startPos)
		return
	}
	if (curChar == "\"") {
		jfParseString(isLive && !jfSliceGrammar && (jfAllLive || nodePath == jfWant))
		if (jfStructErr && !jfLax) return
		if (isLive) jfEmit(nodePath, jfStr, "s", startPos)
	} else if (curChar == "{") {
		jfParseObject(nodePath, isLive)
		if (jfStructErr && !jfLax) return
	} else if (curChar == "[") {
		jfParseArray(nodePath, isLive)
		if (jfStructErr && !jfLax) return
	} else if (jfSliceGrammar) {
		## Anything up to a delimiter is one value here, as the slice reader took it.
		while (1) {
			jfSeek()
			if (jfKc > jfM) break
			restText = jfRest()
			if (!match(restText, /^[^],} \t\n\r]+/)) break
			jfPos += RLENGTH
			if (RLENGTH < length(restText)) break
		}
		if (jfPos == startPos) { jfStructErr = 1 ; return ; }
	} else if (curChar == "t") {
		jfPos += 4
		if (isLive) jfEmit(nodePath, "true", "t", startPos)
	} else if (curChar == "f") {
		jfPos += 5
		if (isLive) jfEmit(nodePath, "false", "f", startPos)
	} else if (curChar == "n") {
		jfPos += 4
		if (isLive) jfEmit(nodePath, "", "z", startPos)
	} else {
		jfBufReset()
		while (1) {
			jfSeek()
			if (jfKc > jfM) break
			restText = jfRest()
			if (!match(restText, /^[-+.eE0-9]+/)) break
			if (isLive) jfBufAdd(substr(restText, 1, RLENGTH))
			jfPos += RLENGTH
			if (RLENGTH < length(restText)) break
		}
		## A zero-length run cannot begin a value, so `{"a":}` is rc 1 not rc 0.
		if (jfPos == startPos && !jfLax) { jfStructErr = 1 ; return ; }
		if (isLive) jfEmit(nodePath, jfBufJoin(), "n", startPos)
	}
	if (jfSliceRawOn && isLive && nodePath == jfWant) {
		if (jfFoundCount == 0) jfFoundValue = jfSlice(startPos, jfPos)
		jfFoundCount++
	}
}

function jfParseObject(nodePath, isLive,   keyPath, curChar, startPos, isKeys, memberCount) {
	startPos = jfPos
	isKeys = (jfKeysOn && isLive && nodePath == jfWant)
	if (isKeys) jfFoundCount++
	memberCount = 0
	jfPos++
	jfSkipWs()
	if (jfCur() == "}") {
		jfPos++
		if (isLive) jfContainerDone(nodePath, "{", 0, startPos)
		return
	}
	while (1) {
		jfSkipWs()
		## The slice grammar wants a key to BE a string; the others skip its first byte.
		if (jfSliceGrammar && jfCur() != "\"") { jfStructErr = 1 ; return ; }
		jfParseString(isLive)
		if (jfStructErr && !jfLax) return
		if (isKeys && jfFoundCount == 1) jfFoundValue = jfFoundValue jfStr "\n"
		jfSkipWs()
		## The separator is required: consuming it blindly read `{"a" 1}` as rc 0.
		if (jfCur() != ":" && !jfLax) { jfStructErr = 1 ; return ; }
		jfPos++
		if (isLive) {
			keyPath = (nodePath == "") ? jfStr : nodePath "." jfStr
			jfParseValue(keyPath, jfLive(keyPath))
		} else {
			jfParseValue("", 0)
		}
		memberCount++
		if (jfStructErr && !jfLax) return
		jfSkipWs()
		curChar = jfCur()
		if (curChar == ",") { jfPos++ ; continue ; }
		if (curChar == "}") { jfPos++ ; break ; }
		jfStructErr = 1
		if (!jfLax) return
		break
	}
	if (isLive) jfContainerDone(nodePath, "{", memberCount, startPos)
}

function jfParseArray(nodePath, isLive,   itemIndex, itemPath, curChar, startPos) {
	startPos = jfPos
	jfPos++
	jfSkipWs()
	itemIndex = 0
	if (jfCur() == "]") {
		jfPos++
		if (isLive) jfContainerDone(nodePath, "[", 0, startPos)
		return
	}
	while (1) {
		if (isLive) {
			itemPath = nodePath "." itemIndex
			jfParseValue(itemPath, jfLive(itemPath))
		} else {
			jfParseValue("", 0)
		}
		if (jfStructErr && !jfLax) return
		itemIndex++
		jfSkipWs()
		curChar = jfCur()
		if (curChar == ",") { jfPos++ ; continue ; }
		if (curChar == "]") { jfPos++ ; break ; }
		jfStructErr = 1
		if (!jfLax) return
		break
	}
	if (isLive) jfContainerDone(nodePath, "[", itemIndex, startPos)
}

function jfStart() {
	jfPos = 1
	jfKc = 1
	jfLoad()
	jfSkipWs()
	jfRootChar = jfCur()
}

## 0 parsed, 1 not a JSON object at all, 2 a fault inside or after it.
function jfParseDocument() {
	jfStart()
	if (jfPos > jfTotal || jfRootChar != "{") return 1
	jfParseValue("", 1)
	if (jfStructErr) return 2
	jfSkipWs()
	if (jfPos <= jfTotal) return 2
	return 0
}

## Library entry: every leaf of one document into jfLeaf / jfLeafSeen.
function jfParseText(docText) {
	jfReset()
	delete jfLeaf
	delete jfLeafSeen
	jfCollectAll = 1
	jfAllLive = 1
	jfOrdered = 0
	jfRecords = 0
	jfNeedOk = 0
	jfBalancedOn = 0
	jfSliceGrammar = 0
	jfAppend(docText, length(docText))
	return jfParseDocument()
}

## Library entry: mode raw|keys on one document. jfLeaf is not touched.
function jfSliceText(docText, slicePath, sliceMode,   sliceRc, savedLax) {
	savedLax = jfLax
	jfReset()
	jfWant = slicePath
	jfLax = 0
	jfCollectAll = 0
	jfAllLive = 0
	jfOrdered = 0
	jfRecords = 0
	jfNeedOk = 0
	jfBalancedOn = 0
	jfSliceGrammar = 1
	jfSliceRawOn = (sliceMode == "raw")
	jfKeysOn = (sliceMode == "keys")
	jfAppend(docText, length(docText))
	sliceRc = jfParseDocument()
	jfSliceGrammar = 0
	jfSliceRawOn = 0
	jfKeysOn = 0
	jfLax = savedLax
	if (sliceRc != 0) return 1
	if (jfFoundCount == 0) return 3
	jfSliceValue = jfFoundValue
	return 0
}

## Library entry: every node, in order, whatever the document holds after it; 0 one clean value with nothing after it, 2 otherwise.
function jfWalkText(docText) {
	jfReset()
	jfNodeN = 0
	jfCollectAll = 0
	jfAllLive = 1
	jfOrdered = 1
	jfRecords = 0
	jfNeedOk = 0
	jfBalancedOn = 0
	jfSliceGrammar = 0
	jfAppend(docText, length(docText))
	jfStart()
	jfParseValue("", 1)
	if (jfStructErr) return 2
	jfSkipWs()
	return (jfPos <= jfTotal) ? 2 : 0
}

## Library entry: the walk with no node kept, each handed to the consumer's jfNodeHook as it passes; 0 one clean value with nothing after it, 1 not an object, 2 a fault. A body of several lines goes in through jfDocLine and one jfDocConsume, which append in place instead of copying the joined body per line.
function jfConsumeText(docText) {
	jfDocReset()
	jfDocLine(docText)
	return jfDocConsume()
}

function jfDocReset() {
	jfReset()
	jfDocLines = 0
}

function jfDocLine(docText) {
	if (jfDocLines) jfAppend("\n", 1)
	jfAppend(docText, length(docText))
	jfDocLines++
}

function jfDocConsume(   consumeRc) {
	jfCollectAll = 0
	jfAllLive = 1
	jfOrdered = 1
	jfRecords = 0
	jfNeedOk = 0
	jfBalancedOn = 0
	jfSliceGrammar = 0
	jfOn = 1
	consumeRc = jfParseDocument()
	jfOn = 0
	return consumeRc
}

## A node's source as the per-file readers spelled it: a string with its quotes, a literal by its name whatever followed its first byte.
function jfNodeRaw(nodeAt,   nodeType) {
	nodeType = jfNodeType[nodeAt]
	if (nodeType == "t") return "true"
	if (nodeType == "f") return "false"
	if (nodeType == "z") return "null"
	if (nodeType == "n") return jfNodeValue[nodeAt]
	return jfSlice(jfNodeFrom[nodeAt], jfNodeTo[nodeAt])
}

function jfRecordsInit(   csvAt, csvCount, csvName) {
	jfRecArray = arrayPath
	if (arrayPath == "" || wantCsv == "") {
		printf("⛔ ERROR: AgentsHarnessJsonField.awk: -v arrayPath=<name> and -v wantCsv=<csv> are both required\n") > "/dev/stderr"
		jfUsageBad = 1
		exit 2
	}
	jfRecWantCount = split(wantCsv, csvName, ",")
	for (csvAt = 1; csvAt <= jfRecWantCount; csvAt++) jfRecWantAt[csvName[csvAt]] = csvAt
	if (jfDialect == "atlassian" && rawList != "") {
		csvCount = split(rawList, csvName, ",")
		for (csvAt = 1; csvAt <= csvCount; csvAt++) jfRecRawAt[csvName[csvAt]] = 1
	}
	jfRecPrefix = arrayPath "."
	jfRecPrefixLen = length(jfRecPrefix)
	jfRecMax = -1
	jfRecBase = 0
	jfApiOk = "true"
	jfApiOkSeen = 0
	jfApiError = ""
	jfRootSeen = 0
	jfArraySeen = 0
}

## The field name a path resolves to under the wanted array, or "" if it is not a direct element (wrong prefix, or not `array.<idx>.*`).
function jfRecFieldAt(leafPath,   restText, itemIdx) {
	if (index(leafPath, jfRecPrefix) != 1) return ""
	restText = substr(leafPath, jfRecPrefixLen + 1)
	itemIdx = restText
	sub(/\..*/, "", itemIdx)
	if (itemIdx !~ /^[0-9]+$/) return ""
	if (index(restText, itemIdx ".") != 1) return ""
	return substr(restText, length(itemIdx) + 2)
}

## Last value wins per cell. The atlassian index stays a STRING, so its row loop compares as strings (rows past index 89 of a longer array are not printed); slack pages are offset numerically.
function jfRecordLeaf(leafPath, leafValue,   restText, itemIdx, fieldName) {
	if (jfDialect == "slack") {
		if (leafPath == "ok") { jfApiOk = leafValue ; jfApiOkSeen = 1 ; return ; }
		if (leafPath == "error") { jfApiError = leafValue ; return ; }
	}
	if (index(leafPath, jfRecPrefix) != 1) return
	restText = substr(leafPath, jfRecPrefixLen + 1)
	itemIdx = restText
	sub(/\..*/, "", itemIdx)
	if (itemIdx !~ /^[0-9]+$/) return
	if (index(restText, itemIdx ".") != 1) return
	fieldName = substr(restText, length(itemIdx) + 2)
	if (!(fieldName in jfRecWantAt)) return
	if (jfDialect == "slack") {
		itemIdx = jfRecBase + itemIdx
		gsub(/[\n\r\t]/, " ", leafValue)
	} else {
		gsub(/\\/, "\\\\", leafValue)
		gsub(/\t/, "\\t", leafValue)
		gsub(/\r/, "\\r", leafValue)
		gsub(/\n/, "\\n", leafValue)
	}
	if (itemIdx > jfRecMax) jfRecMax = itemIdx
	jfRecSeen[itemIdx] = 1
	jfRecCell[itemIdx SUBSEP jfRecWantAt[fieldName]] = leafValue
}

function jfRecordsPrint(   rowAt, colAt, rowText) {
	for (rowAt = 0; rowAt <= jfRecMax; rowAt++) {
		if (!(rowAt in jfRecSeen)) continue
		rowText = ""
		for (colAt = 1; colAt <= jfRecWantCount; colAt++) {
			rowText = rowText (colAt == 1 ? "" : "\t") ((rowAt SUBSEP colAt) in jfRecCell ? jfRecCell[rowAt SUBSEP colAt] : "")
		}
		printf("%s\n", rowText)
	}
}

## Slack pages arrive one per line, each walked on its own.
!jfLibrary && jfRecords && jfDialect == "slack" {
	if (/^## /) next
	jfRecBase = jfRecMax + 1
	jfReset()
	jfAppend($0, length($0))
	jfStart()
	if (jfRootChar == "{" || jfRootChar == "[") jfRootSeen = 1
	jfParseValue("", 1)
	next
}

!jfLibrary {
	if (jfLineSeen) jfAppend("\n" $0, length($0) + 1)
	else jfAppend($0, length($0))
	jfLineSeen = 1
}

END {
	if (!jfLibrary) {
		if (jfRecords) {
			if (jfUsageBad) exit 2
			if (jfDialect == "slack") {
				if (!jfRootSeen) {
					printf("⛔ ERROR: AgentsHarnessJsonField.awk: the %s response was not JSON -- treat as NOT ENUMERATED, never as empty\n", jfRecArray) > "/dev/stderr"
					exit 1
				}
				if (jfApiOkSeen && jfApiOk == "false") {
					printf("⛔ ERROR: AgentsHarnessJsonField.awk: Slack API call failed: ok:false%s -- treat as NOT ENUMERATED, never as empty\n", (jfApiError != "" ? " error=" jfApiError : "")) > "/dev/stderr"
					exit 1
				}
				jfRecordsPrint()
				exit 0
			}
			jfDocRc = jfParseDocument()
			if (jfDocRc == 1) {
				printf("⛔ ERROR: AgentsHarnessJsonField.awk: input is not a JSON object -- an empty read, an HTML error page, or a transport diagnostic captured in place of a response body (wanted array `%s`)\n", jfRecArray) > "/dev/stderr"
				exit 1
			}
			if (jfDocRc == 2) {
				printf("⛔ ERROR: AgentsHarnessJsonField.awk: input did not parse as one complete JSON object -- truncated body or trailing garbage (wanted array `%s`)\n", jfRecArray) > "/dev/stderr"
				exit 1
			}
			if (!jfArraySeen) {
				printf("⛔ ERROR: AgentsHarnessJsonField.awk: no `%s` array in this response -- the result set is UNKNOWN, not empty. A real, empty `[]` sets this flag; only a missing or wrongly-typed field does not\n", jfRecArray) > "/dev/stderr"
				exit 3
			}
			jfRecordsPrint()
			exit 0
		}

		if (jfSliceGrammar || jfMode != "") {
			if (jfWant == "" || !jfSliceGrammar) {
				printf("⛔ ERROR: AgentsHarnessJsonField.awk: pass both `-v jsonPath=...` and one of `-v readMode=raw` or `-v readMode=keys`\n") > "/dev/stderr"
				exit 2
			}
			jfDocRc = jfParseDocument()
			if (jfDocRc == 1) {
				printf("⛔ ERROR: AgentsHarnessJsonField.awk: input is not a JSON object -- an empty read, a diagnostic captured in place of a document, or a line that is not one (wanted path `%s`)\n", jfWant) > "/dev/stderr"
				exit 1
			}
			if (jfDocRc == 2) {
				printf("⛔ ERROR: AgentsHarnessJsonField.awk: input did not parse as one complete JSON object -- truncated body or trailing garbage (wanted path `%s`)\n", jfWant) > "/dev/stderr"
				exit 1
			}
			if (jfFoundCount == 0) exit 3
			if (jfKeysOn) printf("%s", jfFoundValue)
			else printf("%s\n", jfFoundValue)
			exit 0
		}

		if (jfWant == "") {
			printf("⛔ ERROR: AgentsHarnessJsonField.awk: no key path given -- pass one as `-v jsonPath=%s`\n", (jfDialect == "slack") ? "channel.id" : (jfDialect == "atlassian") ? "isLast" : "choices.0.message.content") > "/dev/stderr"
			exit 2
		}

		jfDocRc = jfParseDocument()

		if (jfDocRc == 1) {
			printf("⛔ ERROR: AgentsHarnessJsonField.awk: input is not a JSON object -- an empty read, an HTML error page, or a transport diagnostic captured in place of a response body (wanted path `%s`)\n", jfWant) > "/dev/stderr"
			exit 1
		}

		if (jfDocRc == 2) {
			printf("⛔ ERROR: AgentsHarnessJsonField.awk: input did not parse as one complete JSON object -- truncated body or trailing garbage (wanted path `%s`)\n", jfWant) > "/dev/stderr"
			exit 1
		}

		## Every Slack Web API response carries a top-level `ok`: without it this is other JSON, and its missing field is not an answer.
		if (jfNeedOk && !jfOkSeen) {
			printf("⛔ ERROR: AgentsHarnessJsonField.awk: parsed JSON carries no top-level `ok` key -- not a Slack API response (wanted path `%s`)\n", jfWant) > "/dev/stderr"
			exit 1
		}

		if (jfFoundCount > 1) {
			printf("# AgentsHarnessJsonField.awk: path `%s` occurred %d times at that exact full path (duplicate key in one object, malformed JSON) -- reporting the first\n", jfWant, jfFoundCount) > "/dev/stderr"
		}

		if (jfFoundCount == 0) {
			if (optionalFlag != "1") {
				printf("# AgentsHarnessJsonField.awk: path `%s` is absent from this response (rc 3) -- not an empty value, not present\n", jfWant) > "/dev/stderr"
			}
			exit 3
		}

		if (sentinelFlag == "1") {
			printf("%sX", jfFoundValue)
		} else {
			print jfFoundValue
		}
		exit 0
	}
}
