#!/usr/bin/env awk

# Parses one single-line Slack conversations.history/conversations.replies
# JSON response (stdin, LC_ALL=C for byte safety) and prints one clean
# "ts | user | text" line per message to stdout.
#
# A message's `reactions` array and its `reply_count`/`latest_reply` fields
# sit directly on the message object in both APIs. When present they go on
# that message's HEAD line, BEFORE the text, as "[reactions: NAME xCOUNT
# (USERS)]" (one bracket per distinct reaction) and "[thread: N replies,
# latest at TS]". Before and not after because message text can carry an
# embedded newline: appended, the annotation stranded itself on a trailing
# physical line, where the fan-out tagger read it as a continuation. The
# thread annotation names no author -- conversations.history has no field
# naming the latest reply's author, and `reply_users` is not parsed at all.
#
# Lives here (myx.distro-agents/sh-lib, not myx.common) because it's
# Slack/DistroAgentsTools-specific. Consumers, by call site: the two
# `AgentsToolsCommsSlackCheck` reads in sh-lib/slack/AgentsTools.CommsSlack.decl.include
# (per-DM fan-out leg, single-conversation path), the escalation-thread
# read in sh-lib/questions/AgentsTools.MemberEscalation.exec.include, and the Wait thread
# probe in sh-lib/wait/AgentsTools.MemberWait.decl.include. NOT --intern-op-sweep-input-scan,
# which never invokes this file -- that op feeds AgentsSessionContextCommsItems.awk.
#
# Parsing engine (skipWhitespace/hex2dec/utf8enc/parseString/parseValue/
# parseObject/parseArray) is copied verbatim from myx.common's
# agentMcpJsonParseRequest.awk; only the leaf-emission logic differs. Not a
# general-purpose formatter: only understands the flat messages[] array
# shape Slack's own API actually returns.

BEGIN { msgCount = 0; apiOk = "true"; apiOkSeen = 0; }

## THIS PAGE IS TAKEN FROM THE FRONT. `substr(scanText, scanPos, k)` copies from `scanPos` on, so a page read a character
## or a token at a time from an ever-growing position is quadratic: 1 MB that way is 88 s on this
## machine's awk, and a 258-message thread took 145 s. So what is left of the page is re-sliced once
## every few KB, and every step after that is taken near its start.
function rebaseText() {
	if (scanPos <= 4096) return
	scanText = substr(scanText, scanPos)
	scanPos = 1
	scanLen = length(scanText)
}

function skipWhitespace(   curChar) {
	rebaseText()
	while (scanPos <= scanLen) {
		curChar = substr(scanText, scanPos, 1)
		if (curChar == " " || curChar == "\t" || curChar == "\n" || curChar == "\r") scanPos++
		else break
	}
}

function hex2dec(hexString,   loopIndex, curChar, hexVal, hexAcc) {
	hexAcc = 0
	for (loopIndex = 1; loopIndex <= length(hexString); loopIndex++) {
		curChar = tolower(substr(hexString, loopIndex, 1))
		hexVal = index("0123456789abcdef", curChar) - 1
		hexAcc = hexAcc * 16 + hexVal
	}
	return hexAcc
}

function utf8enc(codePoint,   byteOne, byteTwo, byteThree, byteFour) {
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

## A string is taken a run at a time: the text to the next escape or the closing quote is appended
## whole from one window, so a page of a megabyte costs a pass and not a copy of the page for every
## character of it.
function parseString(   curChar, stringText, hexText, codeVal, hexTwo, codeTwo, codePoint, windowText, escapeAt, quoteAt) {
	rebaseText()
	scanPos++ # skip opening quote
	stringText = ""
	while (scanPos <= scanLen) {
		windowText = substr(scanText, scanPos, 8192)
		escapeAt = index(windowText, "\\")
		quoteAt = index(windowText, "\"")
		if (escapeAt == 0 && quoteAt == 0) {
			stringText = stringText windowText
			scanPos += length(windowText)
			continue
		}
		if (quoteAt > 0 && (escapeAt == 0 || quoteAt < escapeAt)) {
			stringText = stringText substr(windowText, 1, quoteAt - 1)
			scanPos += quoteAt
			return stringText
		}
		stringText = stringText substr(windowText, 1, escapeAt - 1)
		scanPos += escapeAt - 1
		{
			scanPos++
			curChar = substr(scanText, scanPos, 1)
			if (curChar == "\"") stringText = stringText "\""
			else if (curChar == "\\") stringText = stringText "\\"
			else if (curChar == "/") stringText = stringText "/"
			else if (curChar == "b") stringText = stringText "\b"
			else if (curChar == "f") stringText = stringText "\f"
			else if (curChar == "n") stringText = stringText "\n"
			else if (curChar == "r") stringText = stringText "\r"
			else if (curChar == "t") stringText = stringText "\t"
			else if (curChar == "u") {
				hexText = substr(scanText, scanPos + 1, 4)
				codeVal = hex2dec(hexText)
				scanPos += 4
				if (codeVal >= 55296 && codeVal <= 56319 && substr(scanText, scanPos + 1, 2) == "\\u") {
					hexTwo = substr(scanText, scanPos + 3, 4)
					codeTwo = hex2dec(hexTwo)
					if (codeTwo >= 56320 && codeTwo <= 57343) {
						codePoint = 65536 + (codeVal - 55296) * 1024 + (codeTwo - 56320)
						stringText = stringText utf8enc(codePoint)
						scanPos += 6
					} else {
						stringText = stringText utf8enc(codeVal)
					}
				} else {
					stringText = stringText utf8enc(codeVal)
				}
			}
			else stringText = stringText curChar
			scanPos++
		}
	}
	return stringText
}

## A text with every Slack date token in it, `<!date^<epoch>^<token string>|<fallback>>`,
## as its fallback text: what a reader of this rendering can use, where the raw control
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

## A text with no line of it reading as a message head. Message text carries embedded
## newlines, and every reader of this rendering knows a message by its head line,
## "<ts> | <user> |": a line of text shaped like one was read as a message of its own, by
## whoever it named and at the ts it named. So anyone who could post in a thread could put
## a reply there in another's name -- an owner's verdict on a permission -- and an asker could
## in its own question's words. Such a line is printed one space in, where no reader takes
## it for a head; nothing else of the text changes.
## A text that itself STARTS as one of this formatter's own annotations is printed one
## space in. A reader tells who sent a post, and what was clicked under it, by the
## annotation that stands ahead of the text -- AgentsSlackThreadAnswers.awk takes the
## answer of a member with no account of its own by `[sender: X]` -- so that place holds
## the formatter's word only, never what somebody typed.
function ownStart(textValue) {
	return (textValue ~ /^\[(sender|tracking|session|reactions|thread|file|voice): /) ? " " textValue : textValue
}

function ownLines(textValue,   outText) {
	outText = ""
	while (match(textValue, /\n[0-9]+\.[0-9]+ \| /)) {
		outText = outText substr(textValue, 1, RSTART) " "
		textValue = substr(textValue, RSTART + 1)
	}
	return outText textValue
}

## Slack-specific: track ts/user/bot_id/text plus each message's own
## reactions[] array and reply_count/latest_reply fields, per
## message index; print in END once every field has been seen -- field
## order in Slack's real API responses isn't something to depend on.
function emitLeaf(nodePath, rawText, leafValue,   itemIndex, restText, afterIdx, afterReactions, partIndex, afterJ, jNum) {
	if (nodePath == "ok") { apiOk = leafValue; apiOkSeen = 1; return; }
	if (nodePath == "error") { apiError = leafValue; return; }
	if (index(nodePath, "messages.") != 1) return
	restText = substr(nodePath, length("messages.") + 1)
	itemIndex = restText
	sub(/\..*/, "", itemIndex)
	if (itemIndex !~ /^[0-9]+$/) return
	if (itemIndex + 1 > msgCount) msgCount = itemIndex + 1

	if (restText == itemIndex ".ts") { tsOf[itemIndex] = leafValue; return; }
	if (restText == itemIndex ".user") { userOf[itemIndex] = leafValue; return; }
	if (restText == itemIndex ".bot_id" && !(itemIndex in userOf)) { userOf[itemIndex] = leafValue; return; }
	if (restText == itemIndex ".text") { textOf[itemIndex] = leafValue; return; }

	## Everything below is nested under messages.<itemIndex>. -- pull off that
	## prefix once, then match the remaining sub-path.
	if (index(restText, itemIndex ".") != 1) return
	afterIdx = substr(restText, length(itemIndex) + 2)

	if (afterIdx == "reply_count") { replyCountOf[itemIndex] = leafValue; return; }
	if (afterIdx == "latest_reply") { latestReplyOf[itemIndex] = leafValue; return; }
	## `chat.postMessage`'s own `metadata.event_payload.sender` field, present
	## only when the sender asked for it and the read asked `include_all_metadata`
	## back. Absent for every message that carries neither, so this adds nothing
	## to a rendering with no such message.
	if (afterIdx == "metadata.event_payload.sender") { senderOf[itemIndex] = leafValue; return; }
	## S27.8: the run that wrote a tooling message, and the run it was for. They are what lets one run
	## of a member dismiss another run of that member, and never itself.
	if (afterIdx == "metadata.event_payload.author_run") { authorRunOf[itemIndex] = leafValue; return; }
	if (afterIdx == "metadata.event_payload.addressee_run") { addresseeRunOf[itemIndex] = leafValue; return; }
	## The tooling's own tracking posts (AgentsTools.InternOpEventTrackPost.exec.include, the session root) carry `event_payload.tracking`, the kind of the
	## post: a reader that decides whether something is input tells them by this annotation, `[tracking: <kind>]`, never by their text.
	if (afterIdx == "metadata.event_payload.tracking") { trackingOf[itemIndex] = leafValue; return; }
	## and the spawn id of the session it belongs to, `[session: <id>]`, which says whose launch it is (AgentsTools.TrackingDrop.decl.include).
	if (afterIdx == "metadata.event_payload.session") { sessionOf[itemIndex] = leafValue; return; }
	## The body of an event-track post is in its blocks, its `text` only the line a notification shows: the text leaves of its blocks are
	## kept, a block to a line, and stand in for its text (below), so a read of a tooling thread carries what it says. A `tooling` send keeps
	## its own text, whole, with the header `→ *_member_*.` the readers parse (AgentsTrackingDrop.awk, AgentsSessionChatImport.awk).
	if (index(afterIdx, "blocks.") == 1 && afterIdx ~ /\.text$/) {
		partIndex = substr(afterIdx, length("blocks.") + 1)
		sub(/\..*/, "", partIndex)
		if (partIndex !~ /^[0-9]+$/) return
		if (itemIndex in blockTextOf) blockTextOf[itemIndex] = blockTextOf[itemIndex] ((blockLastOf[itemIndex] != partIndex) ? "\n" : " ")
		blockTextOf[itemIndex] = blockTextOf[itemIndex] leafValue
		blockLastOf[itemIndex] = partIndex
		return
	}
	## A message's files (Slack's files[]): each said on the head line as `[file: <id> <name> (<size> bytes, <type>)]`, so a reader and
	## the comms cache know it carried one; the id is what --slack-file-info takes.
	if (index(afterIdx, "files.") == 1) {
		afterReactions = substr(afterIdx, length("files.") + 1)
		partIndex = afterReactions
		sub(/\..*/, "", partIndex)
		if (partIndex !~ /^[0-9]+$/) return
		jNum = partIndex + 0
		if (!(itemIndex in fileCountPerMsg) || jNum + 1 > fileCountPerMsg[itemIndex]) fileCountPerMsg[itemIndex] = jNum + 1
		afterJ = substr(afterReactions, length(partIndex) + 2)
		if (afterJ == "id") fileIdOf[itemIndex, partIndex] = leafValue
		else if (afterJ == "name") fileNameOf[itemIndex, partIndex] = leafValue
		else if (afterJ == "size") fileSizeOf[itemIndex, partIndex] = leafValue
		else if (afterJ == "mimetype") fileTypeOf[itemIndex, partIndex] = leafValue
		return
	}
	if (index(afterIdx, "reactions.") == 1) {
		afterReactions = substr(afterIdx, length("reactions.") + 1)
		partIndex = afterReactions
		sub(/\..*/, "", partIndex)
		if (partIndex !~ /^[0-9]+$/) return
		jNum = partIndex + 0
		if (!(itemIndex in reactionCountPerMsg) || jNum + 1 > reactionCountPerMsg[itemIndex]) reactionCountPerMsg[itemIndex] = jNum + 1
		afterJ = substr(afterReactions, length(partIndex) + 2)
		if (afterJ == "name") reactionNameOf[itemIndex, partIndex] = leafValue
		else if (afterJ == "count") reactionCountOf[itemIndex, partIndex] = leafValue
		else if (index(afterJ, "users.") == 1) {
			if ((itemIndex, partIndex) in reactionUsersOf) reactionUsersOf[itemIndex, partIndex] = reactionUsersOf[itemIndex, partIndex] "," leafValue
			else reactionUsersOf[itemIndex, partIndex] = leafValue
		}
		return
	}
}

function parseValue(nodePath,   curChar, startPos, leafValue, rawText) {
	skipWhitespace()
	curChar = substr(scanText, scanPos, 1)
	if (curChar == "\"") {
		## No raw text is kept for a string: emitLeaf reads its value only, and the position before the
		## string no longer survives parseString's own re-slice.
		emitLeaf(nodePath, "", parseString())
	} else if (curChar == "{") {
		parseObject(nodePath)
	} else if (curChar == "[") {
		parseArray(nodePath)
	} else if (curChar == "t") {
		scanPos += 4
		emitLeaf(nodePath, "true", "true")
	} else if (curChar == "f") {
		scanPos += 5
		emitLeaf(nodePath, "false", "false")
	} else if (curChar == "n") {
		scanPos += 4
		emitLeaf(nodePath, "null", "")
	} else {
		startPos = scanPos
		while (scanPos <= scanLen) {
			curChar = substr(scanText, scanPos, 1)
			if (curChar == "-" || curChar == "+" || curChar == "." || curChar == "e" || curChar == "E" || (curChar >= "0" && curChar <= "9")) scanPos++
			else break
		}
		rawText = substr(scanText, startPos, scanPos - startPos)
		emitLeaf(nodePath, rawText, rawText)
	}
}

function parseObject(nodePath,   keyName, keyPath, curChar) {
	scanPos++ # skip {
	skipWhitespace()
	if (substr(scanText, scanPos, 1) == "}") { scanPos++; return; }
	while (1) {
		skipWhitespace()
		keyName = parseString()
		skipWhitespace()
		scanPos++ # skip :
		keyPath = (nodePath == "") ? keyName : nodePath "." keyName
		parseValue(keyPath)
		skipWhitespace()
		curChar = substr(scanText, scanPos, 1)
		if (curChar == ",") { scanPos++; continue; }
		else if (curChar == "}") { scanPos++; break; }
		else break
	}
}

function parseArray(nodePath,   itemIndex, curChar) {
	scanPos++ # skip [
	skipWhitespace()
	itemIndex = 0
	if (substr(scanText, scanPos, 1) == "]") { scanPos++; return; }
	while (1) {
		parseValue(nodePath "." itemIndex)
		itemIndex++
		skipWhitespace()
		curChar = substr(scanText, scanPos, 1)
		if (curChar == ",") { scanPos++; continue; }
		else if (curChar == "]") { scanPos++; break; }
		else break
	}
}

{ scanText = $0; scanLen = length(scanText); scanPos = 1; parseValue(""); }

## Prints oldest-first (chronological), sorted on ts rather than taken from
## the body's own order: conversations.history returns newest-first and
## conversations.replies oldest-first. Reaction/thread annotations are
## appended to the same line, never a separate output line, so a
## "ts | user | text" parser downstream keeps working unchanged.
END {
	if (apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: Slack API call failed: ok:false%s\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 1
	}

	## Fixed-width seconds then microseconds: the sort compares bytes, never a float, which at 1.8e9 cannot separate two ts a microsecond apart.
	for (keyPos = 0; keyPos < msgCount; keyPos++) {
		tsSeconds = tsOf[keyPos]
		tsFraction = tsOf[keyPos]
		sub(/\..*$/, "", tsSeconds)
		sub(/^[0-9]*\.?/, "", tsFraction)
		sortKeyOf[keyPos] = sprintf("%016d", tsSeconds) substr(tsFraction "000000", 1, 6)
		orderOf[keyPos] = keyPos
	}
	for (sortPos = 1; sortPos < msgCount; sortPos++) {
		sortIdx = orderOf[sortPos]
		sortScan = sortPos - 1
		while (sortScan >= 0 && sortKeyOf[orderOf[sortScan]] > sortKeyOf[sortIdx]) {
			orderOf[sortScan + 1] = orderOf[sortScan]
			sortScan--
		}
		orderOf[sortScan + 1] = sortIdx
	}

	for (emitPos = 0; emitPos < msgCount; emitPos++) {
		loopIndex = orderOf[emitPos]
		annotationText = ""

		## S27.8: BOTH RUNS, on a message from the tooling, printed where the head's own annotations go
		## so the dismissal matcher reads them beside the sender it already reads.
		if (loopIndex in authorRunOf) annotationText = annotationText sprintf(" [author-run: %s]", authorRunOf[loopIndex])
		if (loopIndex in addresseeRunOf) annotationText = annotationText sprintf(" [addressee-run: %s]", addresseeRunOf[loopIndex])
		if (loopIndex in senderOf) annotationText = annotationText sprintf(" [sender: %s]", senderOf[loopIndex])
		if (loopIndex in trackingOf) annotationText = annotationText sprintf(" [tracking: %s]", trackingOf[loopIndex])
		if (loopIndex in sessionOf) annotationText = annotationText sprintf(" [session: %s]", sessionOf[loopIndex])

		if (loopIndex in reactionCountPerMsg) {
			for (partIndex = 0; partIndex < reactionCountPerMsg[loopIndex]; partIndex++) {
				rName = ((loopIndex, partIndex) in reactionNameOf) ? reactionNameOf[loopIndex, partIndex] : "?"
				rCount = ((loopIndex, partIndex) in reactionCountOf) ? reactionCountOf[loopIndex, partIndex] : "?"
				rUsers = ((loopIndex, partIndex) in reactionUsersOf) ? reactionUsersOf[loopIndex, partIndex] : "?"
				annotationText = annotationText sprintf(" [reactions: %s x%s (%s)]", rName, rCount, rUsers)
			}
		}

		if ((loopIndex in replyCountOf) && replyCountOf[loopIndex] + 0 > 0) {
			annotationText = annotationText sprintf(" [thread: %s replies, latest at %s]", \
				replyCountOf[loopIndex], (loopIndex in latestReplyOf ? latestReplyOf[loopIndex] : "?"))
		}

		if (loopIndex in fileCountPerMsg) {
			for (partIndex = 0; partIndex < fileCountPerMsg[loopIndex]; partIndex++) {
				if (!((loopIndex, partIndex) in fileIdOf)) continue
				fName = ((loopIndex, partIndex) in fileNameOf) ? fileNameOf[loopIndex, partIndex] : "?"
				gsub(/[\]\n]/, "_", fName)
				annotationText = annotationText sprintf(" [file: %s %s (%s bytes, %s)]", fileIdOf[loopIndex, partIndex], fName, \
					(((loopIndex, partIndex) in fileSizeOf) ? fileSizeOf[loopIndex, partIndex] : "?"), (((loopIndex, partIndex) in fileTypeOf) ? fileTypeOf[loopIndex, partIndex] : "?"))
			}
		}

		print sprintf("%s | %s |%s %s", tsOf[loopIndex], (loopIndex in userOf ? userOf[loopIndex] : "?"), annotationText, ownStart(ownLines(dateFallbacks(((loopIndex in trackingOf) && trackingOf[loopIndex] != "tooling" && blockTextOf[loopIndex] != "") ? blockTextOf[loopIndex] : textOf[loopIndex]))))
	}
}
