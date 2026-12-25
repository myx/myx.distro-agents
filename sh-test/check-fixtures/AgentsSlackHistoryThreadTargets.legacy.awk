#!/usr/bin/env awk

# Reads one raw Slack conversations.history JSON response on stdin and
# prints one <channel>:<parent-ts> target per parent message whose thread
# activity is worth a follow-up conversations.replies read.
#
# Selection rule (a parent message with reply_count > 0 is emitted when
# ANY of the following hold):
# - "fresh": if -v oldestTs=<ts> is provided, latest_reply is newer than oldestTs
#   (if oldestTs is empty, every thread-having parent counts as fresh)
# - "vane hit": -v vaneId=<user-or-bot-id> is provided (Vane's own resolved
#   Slack id) AND the parent message was posted by vaneId, OR vaneId appears
#   in the parent's own reply_users array (Vane already replied in this
#   thread), OR the parent's own text contains a literal "<@vaneId>" mention
#   (Vane was tagged in this thread's parent). A vane-hit bypasses the
#   freshness gate ONLY where the parent carries no latest_reply to judge it
#   by. A thread whose latest reply is known to be no newer than --oldest
#   holds nothing a cut-off read could show: expanding it cost one
#   conversations.replies read (limit=999) whose every message the caller's
#   own trim then dropped.
#
# -v staleFlag=1 also prints each such skipped vane-hit thread, as
# "stale <channel>:<parent-ts>", so a caller can count it as assessed rather
# than unread. Without it nothing is printed for them.
#
# -v latestFlag=1 appends " <latest_reply>" to each printed target whose parent
# states one, so a caller can rank threads by recency before reading any.
#
# This is intentionally a best-effort widening of the watched-channel sweep,
# not a global mention search: it only sees parent messages present in the
# current conversations.history page. Older untracked thread parents outside
# that page remain undiscoverable without a separate search-capable token/mech
# -- true workspace-wide "tagged anywhere" coverage needs a user token with
# search:read (not currently confirmed available) and is out of this file's
# reach regardless of the vaneId widening above.
#
# MULTI-DOCUMENT INPUT: a human-owner fan-out read (AgentsToolsCommsSlackCheck's
# own two-DM merge, --raw mode) concatenates TWO separate conversations.history
# responses on stdin, each preceded by its own "## dm=<id> identity=<name> ..."
# marker line -- one already present in that data, not added by this script.
# Every per-message array below is scoped to the CURRENT document and reset at
# each such marker (flushDoc/resetDoc) so a second document's message index 0
# can never silently overwrite the first's. A single-document input (every
# caller besides the human-owner fan-out) carries no marker at all, so the
# whole input stays one implicit document and behaves exactly as before.

BEGIN {
	msgCount = 0
	apiOk = "true"
	apiOkSeen = 0
	docChannel = channelId
	linesSeen = 0
}

function resetDoc() {
	delete tsOf
	delete replyCountOf
	delete latestReplyOf
	delete userOf
	delete botIdOf
	delete textOf
	delete replyUsersOf
	msgCount = 0
	apiOk = "true"
	apiOkSeen = 0
	linesSeen = 0
}

function skipWhitespace(   curChar) {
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

function parseString(   curChar, outText, hexText, codeVal, hexTwo, codeTwo, codePoint) {
	scanPos++
	outText = ""
	while (scanPos <= scanLen) {
		curChar = substr(scanText, scanPos, 1)
		if (curChar == "\"") { scanPos++; break; }
		if (curChar == "\\") {
			scanPos++
			curChar = substr(scanText, scanPos, 1)
			if (curChar == "\"") outText = outText "\""
			else if (curChar == "\\") outText = outText "\\"
			else if (curChar == "/") outText = outText "/"
			else if (curChar == "b") outText = outText "\b"
			else if (curChar == "f") outText = outText "\f"
			else if (curChar == "n") outText = outText "\n"
			else if (curChar == "r") outText = outText "\r"
			else if (curChar == "t") outText = outText "\t"
			else if (curChar == "u") {
				hexText = substr(scanText, scanPos + 1, 4)
				codeVal = hex2dec(hexText)
				scanPos += 4
				if (codeVal >= 55296 && codeVal <= 56319 && substr(scanText, scanPos + 1, 2) == "\\u") {
					hexTwo = substr(scanText, scanPos + 3, 4)
					codeTwo = hex2dec(hexTwo)
					if (codeTwo >= 56320 && codeTwo <= 57343) {
						codePoint = 65536 + (codeVal - 55296) * 1024 + (codeTwo - 56320)
						outText = outText utf8enc(codePoint)
						scanPos += 6
					} else {
						outText = outText utf8enc(codeVal)
					}
				} else {
					outText = outText utf8enc(codeVal)
				}
			}
			else outText = outText curChar
			scanPos++
		} else {
			outText = outText curChar
			scanPos++
		}
	}
	return outText
}

function emitLeaf(nodePath, rawText, leafValue,   itemIndex, restText) {
	if (nodePath == "ok") { apiOk = leafValue; apiOkSeen = 1; return ; }
	if (nodePath == "error") { apiError = leafValue; return ; }
	if (index(nodePath, "messages.") != 1) return
	restText = substr(nodePath, length("messages.") + 1)
	itemIndex = restText
	sub(/\..*/, "", itemIndex)
	if (itemIndex !~ /^[0-9]+$/) return
	if (itemIndex + 1 > msgCount) msgCount = itemIndex + 1

	if (restText == itemIndex ".ts") { tsOf[itemIndex] = leafValue; return ; }
	if (restText == itemIndex ".reply_count") { replyCountOf[itemIndex] = leafValue; return ; }
	if (restText == itemIndex ".latest_reply") { latestReplyOf[itemIndex] = leafValue; return ; }
	if (restText == itemIndex ".user") { userOf[itemIndex] = leafValue; return ; }
	if (restText == itemIndex ".bot_id") { botIdOf[itemIndex] = leafValue; return ; }
	if (restText == itemIndex ".text") { textOf[itemIndex] = leafValue; return ; }
	if (index(restText, itemIndex ".reply_users.") == 1) {
		replyUsersOf[itemIndex] = (itemIndex in replyUsersOf) ? replyUsersOf[itemIndex] " " leafValue : leafValue
		return
	}
}

function parseValue(nodePath,   curChar, startPos, leafValue, rawText) {
	skipWhitespace()
	curChar = substr(scanText, scanPos, 1)
	if (curChar == "\"") {
		startPos = scanPos
		leafValue = parseString()
		rawText = substr(scanText, startPos, scanPos - startPos)
		emitLeaf(nodePath, rawText, leafValue)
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
	scanPos++
	skipWhitespace()
	if (substr(scanText, scanPos, 1) == "}") { scanPos++; return ; }
	while (1) {
		skipWhitespace()
		keyName = parseString()
		skipWhitespace()
		scanPos++
		keyPath = (nodePath == "") ? keyName : nodePath "." keyName
		parseValue(keyPath)
		skipWhitespace()
		curChar = substr(scanText, scanPos, 1)
		if (curChar == ",") { scanPos++; continue ; }
		else if (curChar == "}") { scanPos++; break ; }
		else break
	}
}

function parseArray(nodePath,   itemIndex, curChar) {
	scanPos++
	skipWhitespace()
	itemIndex = 0
	if (substr(scanText, scanPos, 1) == "]") { scanPos++; return ; }
	while (1) {
		parseValue(nodePath "." itemIndex)
		itemIndex++
		skipWhitespace()
		curChar = substr(scanText, scanPos, 1)
		if (curChar == ",") { scanPos++; continue ; }
		else if (curChar == "]") { scanPos++; break ; }
		else break
	}
}

# DOCUMENT-BOUNDARY MARKER. Matched BEFORE the catch-all parse rule below --
# same ordering convention InternOpSessionContextScan.include's own
# commsCutoffTrimAwkProgram uses for its heading rule ("must precede the
# buffering rule, so a heading closes the PREVIOUS block and then lands in
# the new one"): a marker here closes the PREVIOUS document (flushDoc, which
# is a safe no-op if nothing has been accumulated yet -- see linesSeen below)
# and opens the new one.
#
# MATCHES MORE THAN THE ONE MARKER PER DOCUMENT, ON PURPOSE, NOT BY ACCIDENT:
# AgentsToolsCommsSlackCheck's own --raw fan-out output actually carries FOUR
# "## dm=" lines for a two-leg read, not two -- a provenance summary line
# per leg ("## dm=<id> ... status=ok"), printed before ANY blob content,
# followed by the inline marker immediately before each leg's own raw JSON
# ("## dm=<id> ... (this DM's own raw API response follows)"). Verified
# against the real emission order in AgentsTools.CommsSlack.decl.include.
# Both shapes share the "## dm=<id>" prefix this rule matches, and the extra,
# earlier (provenance) matches are harmless: flushDoc()'s own linesSeen guard
# makes closing an empty/not-yet-started document a no-op, so the two
# provenance-line hits before any real content simply update docChannel and
# do nothing else, and the real flush only fires once actual message content
# has been parsed under that channel.
/^## dm=/ {
	flushDoc()
	resetDoc()
	docChannel = $0
	sub(/^## dm=/, "", docChannel)
	sub(/ .*/, "", docChannel)
	next
}

{ linesSeen++; scanText = $0; scanLen = length(scanText); scanPos = 1; parseValue("") ; }

# One call per document: from END for the only/last document, and from the
# marker rule above for every document before the last. `channelId`, the
# externally-passed -v value, is untouched here -- it is BEGIN's own initial
# value for docChannel and stays authoritative for the entire input on any
# single-document (no marker) call, exactly reproducing prior behaviour.
function flushDoc(   loopIndex, tsText, replyCount, latestReply, vaneHit) {
	# Nothing accumulated since the last reset (or since start) -- a
	# boundary marker with no real content behind it, never a document to
	# validate or report on. See the marker rule's own comment for why this
	# fires harmlessly on the provenance-line matches.
	if (linesSeen == 0) return

	if (apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: Slack API call failed: ok:false%s\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 1
	}
	# COULD-NOT-PARSE, distinct from "parsed fine, nothing to report".
	# Every real conversations.history response carries an `ok` key, so
	# reaching this point having seen no `ok` at all for THIS document means
	# the input was not the JSON this script parses -- a truncated body, an
	# HTML error page, an empty read. Without this, all three returned rc 0
	# with no output and were indistinguishable from a channel that simply
	# has no threads, which then propagated as a confident "no open
	# threads" upstream.
	#
	# `msgCount == 0` is required alongside it, not optional: the recogniser
	# must not fire on input that clearly DID parse. A response whose
	# messages array came through is parsed input by definition, so a
	# missing `ok` there is a Slack-side shape change to notice separately,
	# not a parse failure to abort on -- and aborting would throw away
	# messages already extracted.
	if (!apiOkSeen && msgCount == 0) {
		printf("⛔ ERROR: could not parse Slack conversations.history response: no `ok` key and no messages -- input was not a parseable API response (truncated body, error page, or empty read), not a channel with no threads\n") > "/dev/stderr"
		exit 1
	}
	for (loopIndex = 0; loopIndex < msgCount; loopIndex++) {
		tsText = tsOf[loopIndex]
		replyCount = ((loopIndex in replyCountOf) ? replyCountOf[loopIndex] + 0 : 0)
		latestReply = ((loopIndex in latestReplyOf) ? latestReplyOf[loopIndex] + 0 : 0)
		if (tsText == "" || replyCount <= 0) continue

		freshFlag = (oldestTs == "" || latestReply > (oldestTs + 0))

		vaneHit = 0
		if (vaneId != "") {
			if ((loopIndex in userOf) && userOf[loopIndex] == vaneId) vaneHit = 1
			if ((loopIndex in botIdOf) && botIdOf[loopIndex] == vaneId) vaneHit = 1
			if ((loopIndex in replyUsersOf) && index(" " replyUsersOf[loopIndex] " ", " " vaneId " ") > 0) vaneHit = 1
			if ((loopIndex in textOf) && index(textOf[loopIndex], "<@" vaneId ">") > 0) vaneHit = 1
		}

		if (!freshFlag && !vaneHit) continue
		## Known stale: the newest reply is at or before the cut-off, so the
		## thread read would be trimmed to nothing. Only a vane hit gets here.
		if (!freshFlag && (loopIndex in latestReplyOf) && latestReplyOf[loopIndex] != "") {
			if (staleFlag) print "stale " docChannel ":" tsText
			continue
		}
		if (latestFlag && (loopIndex in latestReplyOf) && latestReplyOf[loopIndex] != "") print docChannel ":" tsText " " latestReplyOf[loopIndex]
		else print docChannel ":" tsText
	}
}

END {
	flushDoc()
}
