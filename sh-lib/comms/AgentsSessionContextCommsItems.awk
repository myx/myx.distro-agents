#!/usr/bin/env awk

# Turns one comms API response (stdin, one line, LC_ALL=C) into the
# session-context document's own per-item block shape, defined by
# sh-lib/templates/session-context.document.format.md.
#
# `-v sourceKind=slack|trello`; Slack additionally takes `-v watchedName=<watched-target-name>`
# and `-v channelId=<channel-id>`.
#
# Empty is not the same as failed: a Slack `"ok":false` inside a 200 body, or a
# Trello plain-text error line with curl still exiting 0, goes to stderr and exits 1.
#
# LC_ALL=C is required, not advisory: `split(lineText, charList, "")` counts characters rather
# than bytes under a UTF-8 locale, and dropping it parses emoji subtly wrong.

BEGIN {
	itemCount = 0
	apiOk = "true"
	apiOkSeen = 0
	sawJsonRoot = 0
	legChannel = channelId
	legIdentity = ""
	if (sourceKind != "slack" && sourceKind != "trello") {
		printf("⛔ ERROR: AgentsSessionContextCommsItems.awk: -v sourceKind= must be slack or trello, got: %s\n", sourceKind) > "/dev/stderr"
		## `exit` in BEGIN still runs END, which would otherwise add a second error.
		kindBad = 1
		exit 1
	}
}

function skipSpace(   oneChar) {
	while (cursorAt <= charTotal) {
		oneChar = charList[cursorAt]
		if (oneChar == " " || oneChar == "\t" || oneChar == "\n" || oneChar == "\r") cursorAt++
		else break
	}
}

function hexToDecimal(hexText,   loopAt, oneChar, valueNo, hexSum) {
	hexSum = 0
	for (loopAt = 1; loopAt <= length(hexText); loopAt++) {
		oneChar = tolower(substr(hexText, loopAt, 1))
		valueNo = index("0123456789abcdef", oneChar) - 1
		hexSum = hexSum * 16 + valueNo
	}
	return hexSum
}

function utfEncode(codePoint,   byteOne, byteTwo, byteThree, byteFour) {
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

function parseString(   oneChar, builtText, hexQuad, highCode, lowQuad, lowCode, codePoint) {
	cursorAt++ # skip opening quote
	builtText = ""
	while (cursorAt <= charTotal) {
		oneChar = charList[cursorAt]
		if (oneChar == "\"") { cursorAt++; break; }
		if (oneChar == "\\") {
			cursorAt++
			oneChar = charList[cursorAt]
			if (oneChar == "\"") builtText = builtText "\""
			else if (oneChar == "\\") builtText = builtText "\\"
			else if (oneChar == "/") builtText = builtText "/"
			else if (oneChar == "b") builtText = builtText "\b"
			else if (oneChar == "f") builtText = builtText "\f"
			else if (oneChar == "n") builtText = builtText "\n"
			else if (oneChar == "r") builtText = builtText "\r"
			else if (oneChar == "t") builtText = builtText "\t"
			else if (oneChar == "u") {
				hexQuad = charList[cursorAt+1] charList[cursorAt+2] charList[cursorAt+3] charList[cursorAt+4]
				highCode = hexToDecimal(hexQuad)
				cursorAt += 4
				if (highCode >= 55296 && highCode <= 56319 && (charList[cursorAt+1] charList[cursorAt+2]) == "\\u") {
					lowQuad = charList[cursorAt+3] charList[cursorAt+4] charList[cursorAt+5] charList[cursorAt+6]
					lowCode = hexToDecimal(lowQuad)
					if (lowCode >= 56320 && lowCode <= 57343) {
						codePoint = 65536 + (highCode - 55296) * 1024 + (lowCode - 56320)
						builtText = builtText utfEncode(codePoint)
						cursorAt += 6
					} else {
						builtText = builtText utfEncode(highCode)
					}
				} else {
					builtText = builtText utfEncode(highCode)
				}
			}
			else builtText = builtText oneChar
			cursorAt++
		} else {
			builtText = builtText oneChar
			cursorAt++
		}
	}
	return builtText
}

## One `key: value` per line: an embedded newline in a value would forge a key line.
function oneLine(valueNo) {
	gsub(/[\n\r\t]/, " ", valueNo)
	return valueNo
}

## A text with every Slack date token in it, `<!date^<epoch>^<token string>|<fallback>>`,
## as its fallback text: what a reader of this document can use, where the raw control
## string is noise. The tooling's own posts carry them (sh-lib/slack/AgentsSlackDate.awk, whose
## sldFallbacks this is, word for word; a copy, because this file runs with no other
## loaded, as it carries its JSON engine).
function dateFallbacks(textValue,   outText, tokenText, barAt) {
	outText = ""
	while (match(textValue, /<!date\^[0-9]+\^[^|>]*\|[^>]*>/)) {
		tokenText = substr(textValue, RSTART, RLENGTH)
		outText = outText substr(textValue, 1, RSTART - 1)
		textValue = substr(textValue, RSTART + RLENGTH)
		barAt = index(tokenText, "|")
		outText = outText substr(tokenText, barAt + 1, length(tokenText) - barAt - 1)
	}
	return outText textValue
}

## A raw `U…` beside the handle it belongs to, when the caller supplied a map.
## The id stays and the handle is added, never substituted: a reader needs the
## name, and every follow-up call in this family is addressed by the id, so
## dropping either one costs the other. An id the map does not carry is printed
## as it is -- unnamed, never blank.
##
## The map travels in the ENVIRONMENT, not through `-v`: one-true-awk rejects a
## newline inside a `-v` assigned value outright ("awk: newline in string ... at
## source line 1"), and this map is one entry per line. `-v` would separately backslash-decode what it carried.
function whoIs(userId,   rawText, lineTotal, loopAt, fieldList) {
	if (!handlesLoaded) {
		handlesLoaded = 1
		rawText = ENVIRON["COMMS_USER_HANDLES"]
		lineTotal = split(rawText, handleLines, "\n")
		for (loopAt = 1; loopAt <= lineTotal; loopAt++) {
			if (handleLines[loopAt] == "") continue
			split(handleLines[loopAt], fieldList, "\t")
			if (fieldList[1] != "" && fieldList[2] != "") handleOf[fieldList[1]] = fieldList[2]
		}
	}
	if (userId == "") return "?"
	if (userId in handleOf) return userId " (" handleOf[userId] ")"
	return userId
}

## Who a message is from and who it is for, so no reader parses the header itself.
## The team's own send writes one header line ahead of the body:
##   [<mark> ]*_<from>_*[ @<alias>] → <addressee>[; <addressee>]...<.>
## where each addressee is `[<mark> ]*_<member>_*[ <handle>]`, `<@U…>`, `<#C…>`, or the
## whole field is `@here` -- addressed to nobody in particular. Sets hdrAuthor and
## hdrAddressees; both empty when the text carries no such header.
function readHeader(messageText,   arrowAt, fromPart, toPart, endPos, entryTotal, entryList, entryAt, entryText, personName, builtText) {
	hdrAuthor = "" ; hdrAddressees = ""
	arrowAt = index(messageText, " → ")
	if (arrowAt == 0) return
	fromPart = substr(messageText, 1, arrowAt - 1)
	if (!match(fromPart, /\*_[^*]+_\*/)) return
	## The header is the message's first line: nothing but a mark may stand before the sender.
	if (RSTART > 1 && substr(fromPart, 1, RSTART - 1) ~ /[^ ]+ [^ ]/) return
	hdrAuthor = substr(fromPart, RSTART + 2, RLENGTH - 4)
	toPart = substr(messageText, arrowAt + length(" → "))
	## The field ends at the first `.` that closes it: end of text, or `. ` before the body.
	endPos = index(toPart, ". ")
	if (endPos == 0) { endPos = length(toPart) ; if (substr(toPart, endPos, 1) == ".") endPos-- ; else endPos = length(toPart) ; }
	else endPos--
	toPart = substr(toPart, 1, endPos)
	## A post that names nobody is headed "this conversation", which the send writes; "@here" is the older form, read as well.
	if (toPart == "this conversation" || toPart == "@here") { hdrAddressees = "@here (unaddressed)" ; return ; }
	entryTotal = split(toPart, entryList, "; ")
	builtText = ""
	for (entryAt = 1; entryAt <= entryTotal; entryAt++) {
		entryText = entryList[entryAt]
		if (match(entryText, /\*_[^*]+_\*/)) personName = substr(entryText, RSTART + 2, RLENGTH - 4)
		else if (match(entryText, /<@[A-Z0-9]+>/)) personName = whoIs(substr(entryText, RSTART + 2, RLENGTH - 3))
		else if (match(entryText, /<#[A-Z0-9]+>/)) personName = substr(entryText, RSTART + 2, RLENGTH - 3)
		else personName = entryText
		if (personName != "") builtText = builtText (builtText == "" ? "" : ", ") personName
	}
	hdrAddressees = builtText
}

## No header: the platform's own mentions in the text are the addressees, a
## channel-wide mention is nobody in particular, and none at all is said as such.
function textMentions(messageText,   restText, builtText, userId) {
	if (messageText ~ /<!(here|channel|everyone)>/) return "@here (unaddressed)"
	builtText = "" ; restText = messageText
	while (match(restText, /<@[A-Z0-9]+(\|[^>]*)?>/)) {
		userId = substr(restText, RSTART + 2, RLENGTH - 3)
		sub(/\|.*/, "", userId)
		builtText = builtText (builtText == "" ? "" : ", ") whoIs(userId)
		restText = substr(restText, RSTART + RLENGTH)
	}
	return (builtText == "" ? "(none stated)" : builtText)
}

## Prints the current leg under its own legChannel; resetLeg() is the separate reset.
function flushLeg(   loopAt, oneText) {
	if (itemCount == 0) return
	for (loopAt = 0; loopAt < itemCount; loopAt++) {
		printf("## slack-message %s:%s\n", legChannel, tsOf[loopAt])
		printf("source: %s\n", watchedName)
		printf("channel: %s\n", legChannel)
		if (legIdentity != "") printf("identity: %s\n", legIdentity)
		printf("ts: %s\n", tsOf[loopAt])
		printf("user: %s\n", (loopAt in userOf) ? whoIs(userOf[loopAt]) : "?")
		## A date token reads as its fallback, in the header fields and in the text alike.
		oneText = oneLine(dateFallbacks(textOf[loopAt]))
		readHeader(oneText)
		if (hdrAuthor != "") {
			printf("author: %s\n", hdrAuthor)
			printf("addressees: %s\n", (hdrAddressees == "" ? "(none stated)" : hdrAddressees))
		} else {
			printf("author: %s\n", (loopAt in userOf) ? whoIs(userOf[loopAt]) : "?")
			printf("addressees: %s\n", textMentions(oneText))
		}
		if (loopAt in threadTsOf) printf("thread-ts: %s\n", threadTsOf[loopAt])
		if ((loopAt in replyCountOf) && replyCountOf[loopAt] + 0 > 0) printf("reply-count: %s\n", replyCountOf[loopAt])
		printf("text: %s\n", oneText)
		printf("\n")
	}
}

function resetLeg() {
	delete tsOf
	delete userOf
	delete textOf
	delete threadTsOf
	delete replyCountOf
	itemCount = 0
}

function emitLeaf(leafPath, rawText, leafValue,   restText, itemAt, fieldName) {
	if (sourceKind == "slack") {
		if (leafPath == "ok") { apiOk = leafValue; apiOkSeen = 1; return; }
		if (leafPath == "error") { apiError = leafValue; return; }
		if (index(leafPath, "messages.") != 1) return
		restText = substr(leafPath, length("messages.") + 1)
	} else {
		## Trello returns a bare top-level array, so every path arrives as `.<idx>.<field>`.
		restText = leafPath
		sub(/^\./, "", restText)
	}

	itemAt = restText
	sub(/\..*/, "", itemAt)
	if (itemAt !~ /^[0-9]+$/) return
	if (itemAt + 1 > itemCount) itemCount = itemAt + 1
	if (index(restText, itemAt ".") != 1) return
	fieldName = substr(restText, length(itemAt) + 2)

	if (sourceKind == "slack") {
		if (fieldName == "ts") { tsOf[itemAt] = leafValue; return; }
		if (fieldName == "user") { userOf[itemAt] = leafValue; return; }
		if (fieldName == "bot_id" && !(itemAt in userOf)) { userOf[itemAt] = leafValue; return; }
		if (fieldName == "text") { textOf[itemAt] = leafValue; return; }
		if (fieldName == "thread_ts") { threadTsOf[itemAt] = leafValue; return; }
		if (fieldName == "reply_count") { replyCountOf[itemAt] = leafValue; return; }
		return
	}

	if (fieldName == "id") { idOf[itemAt] = leafValue; return; }
	if (fieldName == "type") { typeOf[itemAt] = leafValue; return; }
	if (fieldName == "date") { dateOf[itemAt] = leafValue; return; }
	if (fieldName == "unread") { unreadOf[itemAt] = leafValue; return; }
	if (fieldName == "memberCreator.username") { fromOf[itemAt] = leafValue; return; }
	if (fieldName == "data.text") { textOf[itemAt] = leafValue; return; }
	if (fieldName == "data.card.name") { cardOf[itemAt] = leafValue; return; }
	if (fieldName == "data.board.name") { boardOf[itemAt] = leafValue; return; }
}

function parseValue(leafPath,   oneChar, startAt, leafValue, rawText, rawPos) {
	skipSpace()
	oneChar = charList[cursorAt]
	if (oneChar == "\"") {
		leafValue = parseString()
		emitLeaf(leafPath, "", leafValue)
	} else if (oneChar == "{") {
		if (leafPath == "") sawJsonRoot = 1
		parseObject(leafPath)
	} else if (oneChar == "[") {
		if (leafPath == "") sawJsonRoot = 1
		parseArray(leafPath)
	} else if (oneChar == "t") {
		cursorAt += 4
		emitLeaf(leafPath, "true", "true")
	} else if (oneChar == "f") {
		cursorAt += 5
		emitLeaf(leafPath, "false", "false")
	} else if (oneChar == "n") {
		cursorAt += 4
		emitLeaf(leafPath, "null", "")
	} else {
		startAt = cursorAt
		while (cursorAt <= charTotal) {
			oneChar = charList[cursorAt]
			if (oneChar == "-" || oneChar == "+" || oneChar == "." || oneChar == "e" || oneChar == "E" || (oneChar >= "0" && oneChar <= "9")) cursorAt++
			else break
		}
		rawText = ""
		for (rawPos = startAt; rawPos < cursorAt; rawPos++) rawText = rawText charList[rawPos]
		emitLeaf(leafPath, rawText, rawText)
	}
}

function parseObject(leafPath,   keyName, keyPath, oneChar) {
	cursorAt++ # skip {
	skipSpace()
	if (charList[cursorAt] == "}") { cursorAt++; return; }
	while (1) {
		skipSpace()
		keyName = parseString()
		skipSpace()
		cursorAt++ # skip :
		keyPath = (leafPath == "") ? keyName : leafPath "." keyName
		parseValue(keyPath)
		skipSpace()
		oneChar = charList[cursorAt]
		if (oneChar == ",") { cursorAt++; continue; }
		else if (oneChar == "}") { cursorAt++; break; }
		else break
	}
}

function parseArray(leafPath,   itemAt, oneChar) {
	cursorAt++ # skip [
	skipSpace()
	itemAt = 0
	if (charList[cursorAt] == "]") { cursorAt++; return; }
	while (1) {
		parseValue(leafPath "." itemAt)
		itemAt++
		skipSpace()
		oneChar = charList[cursorAt]
		if (oneChar == ",") { cursorAt++; continue; }
		else if (oneChar == "]") { cursorAt++; break; }
		else break
	}
}

## Leg-boundary marker (Slack only), matched before the catch-all parse rule below:
## flushes the previous leg under its own channel id, resets, opens the new leg.
## More than one marker per leg is expected; flushLeg()'s itemCount guard makes the
## extra hits update legChannel and nothing else.
sourceKind == "slack" && /^## dm=/ {
	flushLeg()
	resetLeg()
	legChannel = $0
	sub(/^## dm=/, "", legChannel)
	sub(/ .*/, "", legChannel)
	## `identity=<user|bot>` on the marker line is optional; absent leaves this "".
	legIdentity = $0
	if (legIdentity ~ /identity=/) {
		sub(/^.*identity=/, "", legIdentity)
		sub(/ .*/, "", legIdentity)
	} else {
		legIdentity = ""
	}
	next
}

## One split, then sc[p] per byte: substr() per call makes the walk quadratic.
{ lineText = $0; charTotal = split(lineText, charList, ""); cursorAt = 1; parseValue(""); }

END {
	if (kindBad) exit 1
	if (!sawJsonRoot) {
		## Trello's own failure shape: a plain-text body with curl exiting 0.
		printf("⛔ ERROR: AgentsSessionContextCommsItems.awk: %s response was not JSON -- treat as NOT SCANNED, never as empty\n", sourceKind) > "/dev/stderr"
		exit 1
	}
	if (sourceKind == "slack" && apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: AgentsSessionContextCommsItems.awk: Slack API call failed: ok:false%s -- treat as NOT SCANNED, never as empty\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 1
	}

	if (sourceKind == "slack") {
		flushLeg()
	} else {
		## Oldest first. Trello's notifications endpoint returns newest-first, so
		## the array is walked BACKWARDS here -- every list an input-scan returns is
		## ordered oldest to newest, and a source's own ordering is not the
		## document's. The Slack path above reaches the same order by sorting on
		## `ts`; Trello carries no comparable key on every notification, so its own
		## documented ordering is reversed rather than a key invented for it.
		for (loopAt = itemCount - 1; loopAt >= 0; loopAt--) {
			printf("## trello-notification %s\n", idOf[loopAt])
			printf("type: %s\n", (loopAt in typeOf) ? typeOf[loopAt] : "?")
			printf("date: %s\n", (loopAt in dateOf) ? dateOf[loopAt] : "?")
			printf("unread: %s\n", (loopAt in unreadOf) ? unreadOf[loopAt] : "?")
			printf("from: %s\n", (loopAt in fromOf) ? fromOf[loopAt] : "?")
			if (loopAt in boardOf) printf("board: %s\n", oneLine(boardOf[loopAt]))
			if (loopAt in cardOf) printf("card: %s\n", oneLine(cardOf[loopAt]))
			if (loopAt in textOf) printf("text: %s\n", oneLine(textOf[loopAt]))
			printf("\n")
		}
	}
}
