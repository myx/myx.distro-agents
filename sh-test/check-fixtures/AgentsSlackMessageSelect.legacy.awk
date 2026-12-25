#!/usr/bin/env awk

# Reads one raw Slack conversations.replies (or conversations.history) JSON
# response on stdin and prints back the SAME response narrowed to exactly one
# message: the element whose own `ts` equals -v wantTs=<ts>, byte-verbatim,
# re-wrapped as {"ok":true,"messages":[<that message object>]}.
#
# WHY THIS EXISTS. `conversations.history` does not return thread replies at
# all: asked for a reply's own ts it answers {"ok":true,"messages":[],...} --
# success, empty array -- and a caller reads that as "no reply yet" rather than
# "wrong endpoint for this question." `conversations.replies` answers for a
# parent ts, a reply ts AND a plain non-threaded ts alike (measured, all three
# against a real DM), so it is the endpoint that can actually see everything it
# was asked to see. The cost of that is that it returns the surrounding thread,
# not one message -- so a single-message read has to pick its own message back
# out of the thread, which is this file's whole job. Without it, moving the
# read onto the right endpoint would silently change the op's contract from
# "one message" to "a thread."
#
# THREE OUTCOMES, all distinguishable by exit status, never by an empty stdout:
#
#   rc 0 -- read-and-found. The requested ts is present in the response;
#           its message object is printed on stdout.
#   rc 1 -- read-but-absent. The response parsed, but no element carries the
#           requested ts. This is a COULD-NOT-READ, never "no messages": a
#           caller must not be able to conclude "nothing there" from a call
#           that could not have seen the thing it asked about.
#   rc 2 -- could-not-parse / ok:false. The input was not a usable API
#           response (truncated body, error page, empty read) or Slack itself
#           refused. Kept distinct from rc 1 so "the read worked and the
#           message is not there" never reads the same as "the read did not
#           work."
#
# Selection is an EXACT ts match, tested positively on presence of a matching
# element -- never a negation against an empty array. Both sides are forced to
# string comparison (the `x ""` concatenations below), because a ts like
# 1786361564.517149 is a strnum to awk and a numeric comparison would happily
# equate two distinct ts values that differ only past the float's precision.
#
# WHAT THE OUTPUT ENVELOPE IS, AND IS NOT. The message object is reproduced
# exactly as Slack sent it -- every field, reaction, block and attachment
# untouched, since it is a raw substring of the response, not a re-serialised
# copy. The envelope around it is synthesised, and deliberately carries only
# `ok` and `messages`: the response's own `has_more`/`response_metadata`
# describe the THREAD's pagination, and carrying them beside a single selected
# message would describe something the output no longer contains.
#
# Parsing engine (skipWhitespace/hex2dec/utf8enc/parseString/parseValue/parseObject/
# parseArray) is the same recursive-descent parser the sibling
# AgentsSlackMessagesFormat.awk / AgentsSlackHistoryThreadTargets.awk carry,
# itself copied from myx.common's agentMcpJsonParseRequest.awk -- only the
# emission logic differs (a raw object slice instead of formatted leaf fields).
# Reusing the family's own proven parser is the point: a "pick one JSON element"
# one-liner in sed/grep is exactly the fragile, dialect-dependent shape this
# file family has already been bitten by.
#
# Same single-line-response assumption every sibling in this family makes:
# Slack's API answers one JSON document on one line, and state accumulates
# across input lines rather than resetting per line.

BEGIN {
	msgCount = 0
	apiOk = "true"
	apiOkSeen = 0
	fatalCode = 0
	# The wanted ts is the whole question this script answers; without it there
	# is nothing to select, and selecting "the first one" would be a guess.
	if ((wantTs "") == "") {
		printf("⛔ ERROR: AgentsSlackMessageSelect.awk: -v wantTs=<ts> is required -- this script selects one message by its own exact ts and has nothing to select without one\n") > "/dev/stderr"
		fatalCode = 2
		exit 2
	}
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
	scanPos++ # skip opening quote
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

## Only three leaves matter here: the response's own `ok`/`error`, and each
## message's own `ts` -- everything else about a message travels in the raw
## slice captured by parseValue below, so there is nothing to accumulate for it.
function emitLeaf(nodePath, rawText, leafValue,   itemIndex, restText) {
	if (nodePath == "ok") { apiOk = leafValue; apiOkSeen = 1; return; }
	if (nodePath == "error") { apiError = leafValue; return; }
	if (index(nodePath, "messages.") != 1) return
	restText = substr(nodePath, length("messages.") + 1)
	itemIndex = restText
	sub(/\..*/, "", itemIndex)
	if (itemIndex !~ /^[0-9]+$/) return
	if (itemIndex + 1 > msgCount) msgCount = itemIndex + 1
	if (restText == itemIndex ".ts") { tsOf[itemIndex] = leafValue; return; }
}

## "" for anything that is not a direct element of the top-level messages
## array -- a nested object inside a message (a block, an attachment, a file)
## has a longer path and must NOT be captured as a message of its own.
function messageIndexOfPath(nodePath,   restText) {
	if (index(nodePath, "messages.") != 1) return ""
	restText = substr(nodePath, length("messages.") + 1)
	if (restText !~ /^[0-9]+$/) return ""
	return restText
}

function parseValue(nodePath,   curChar, startPos, leafValue, rawText, msgIdx) {
	skipWhitespace()
	curChar = substr(scanText, scanPos, 1)
	if (curChar == "\"") {
		startPos = scanPos
		leafValue = parseString()
		rawText = substr(scanText, startPos, scanPos - startPos)
		emitLeaf(nodePath, rawText, leafValue)
	} else if (curChar == "{") {
		## The raw slice is taken around the recursive parse, not reconstructed
		## after it: scanPos is the parser's own cursor, so the object's exact byte
		## extent is [startPos, scanPos) once parseObject returns. That is what keeps the
		## selected message byte-identical to what Slack sent, rather than a
		## lossy re-serialisation of the fields this script happens to know.
		msgIdx = messageIndexOfPath(nodePath)
		if (msgIdx != "") {
			startPos = scanPos
			parseObject(nodePath)
			rawOf[msgIdx] = substr(scanText, startPos, scanPos - startPos)
			if (msgIdx + 1 > msgCount) msgCount = msgIdx + 1
		} else {
			parseObject(nodePath)
		}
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

END {
	## A BEGIN-time refusal must not be re-decided here by the outcome tests
	## below, which would all read "nothing parsed" and report the wrong reason.
	if (fatalCode != 0) exit fatalCode

	## Outcome rc 2, first half: Slack itself refused. The calling op already
	## turns ok:false into a failure of its own, so this is the second line of
	## defence rather than the only one -- but a script that printed a clean
	## "message not found" for an ok:false response would be reporting the wrong
	## fact, so it is tested here too.
	if (apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: AgentsSlackMessageSelect.awk: Slack API call failed: ok:false%s\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 2
	}

	## Outcome rc 2, second half: COULD-NOT-PARSE, distinct from "parsed fine,
	## the message is not in there." Every real API response carries an `ok`
	## key, so reaching here having seen no `ok` AND no messages means the input
	## was not the JSON this script parses. Both conditions are required: a
	## response whose messages array came through did parse by definition, and a
	## missing `ok` there is a Slack-side shape change to notice separately.
	if (!apiOkSeen && msgCount == 0) {
		printf("⛔ ERROR: AgentsSlackMessageSelect.awk: could not parse the Slack response: no `ok` key and no messages -- the input was not a parseable API response (truncated body, error page, or empty read), NOT a conversation with nothing in it\n") > "/dev/stderr"
		exit 2
	}

	## Outcome rc 0: read-and-found. A positive test for an element carrying the
	## requested ts -- the loop concludes only by finding one, never by finding
	## the array empty.
	for (loopIndex = 0; loopIndex < msgCount; loopIndex++) {
		if (!(loopIndex in rawOf)) continue
		if ((tsOf[loopIndex] "") != (wantTs "")) continue
		printf("{\"ok\":true,\"messages\":[%s]}\n", rawOf[loopIndex])
		exit 0
	}

	## Outcome rc 1: read-but-absent. Named with the ts that was actually asked
	## for, and with how many messages were seen instead, so the report can be
	## acted on without a second investigation.
	printf("⛔ ERROR: AgentsSlackMessageSelect.awk: COULD NOT READ message ts=%s -- the call succeeded and returned %d message(s), none of them carrying that ts. This is a failed read, NOT an empty conversation: nothing here supports concluding that the message does not exist.\n", wantTs, msgCount) > "/dev/stderr"
	exit 1
}
