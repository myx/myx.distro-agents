#!/usr/bin/env awk

# Reads one single-line Slack conversations.info JSON response (fed on
# stdin, run under LC_ALL=C for byte safety) and prints the conversation's
# OWN counterparty -- the `channel.user` field of a DM -- and nothing else.
# Exactly one line of output for a DM, zero lines for anything that has no
# single counterparty (a public/private channel, an mpim).
#
# WHY THIS FILE EXISTS AT ALL, i.e. why the counterparty is parsed and not
# pattern-matched. The control in AgentsTools.CommsSlack.decl.include used
# to read the counterparty with
#     sed -n 's/.*"user":"\([UW][^"]*\)".*/\1/p' | head -1
# and that is wrong by construction: BRE `.*` is greedy, so the leading
# `.*` eats as much as it can and the capture lands on the LAST
# `"user":"..."` in the payload, not the channel's own one. A real
# conversations.info body for a DM carries several of them --
#     {"ok":true,"channel":{"id":"D...","user":"<the counterparty>",
#       "latest":{"user":"<whoever spoke last>",
#         "bot_profile":{"user_id":"<the app's own user>"}}}}
# -- so the control was reporting the most recent speaker, or a bot profile,
# instead of the party the conversation is with.
#
# It passed its own verification anyway, by coincidence: at the time it was
# first checked, the newest message in that DM happened to be from the very
# party the control expected, so the last `"user"` incidentally equalled the
# expected one. The check was real; the mechanism underneath it had never
# once read the counterparty. Every green that control produced before the
# fix is unproven, not evidence.
#
# There is deliberately NO cleverer regex here. `sed` has no non-greedy
# quantifier in BRE, and the GNU-only constructs that could fake one (`\|`
# alternation, PCRE `.*?`) are exactly what this family forbids for
# Darwin/FreeBSD/Linux parity -- a greedy/non-greedy fight in a BRE is how
# this bug happened in the first place. The payload is therefore parsed
# structurally, by full key path, so `channel.user` is the only thing that
# can ever match: `channel.latest.user` and
# `channel.latest.bot_profile.user_id` are different paths and are ignored
# by construction, not by anchoring luck. Do not "simplify" this back into a
# one-liner.
#
# Parsing engine (skipWhitespace/hex2dec/utf8enc/parseString/parseValue/
# parseObject/parseArray) is copied verbatim from AgentsSlackMessagesFormat.awk
# in this same directory (which in turn copied it from myx.common's
# agentMcpJsonParseRequest.awk) -- same recursive-descent JSON parser, only
# the leaf-emission logic differs.

BEGIN {
	apiOk = "true"
	apiOkSeen = 0
	channelSeen = 0
	isIm = ""
	counterpartyId = ""
}

function skipWhitespace(   curChar) {
	while (scanPos <= scanLen) {
		curChar = substr(scanText, scanPos, 1)
		if (curChar == " " || curChar == "\t" || curChar == "\n" || curChar == "\r") scanPos++
		else break
	}
}

function hex2dec(hexString,   hexIndex, curChar, hexVal, hexAcc) {
	hexAcc = 0
	for (hexIndex = 1; hexIndex <= length(hexString); hexIndex++) {
		curChar = tolower(substr(hexString, hexIndex, 1))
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

## Full-path equality only -- never a substring/prefix test. `channel.user`
## is the channel object's own field; `channel.latest.user` and
## `channel.latest.bot_profile.user_id` are other paths entirely and fall
## through untouched, which is the whole point of parsing rather than
## matching. Fields are recorded here and judged in END: Slack's own field
## order is not something to depend on, so `is_im` may well arrive after
## `user`.
function emitLeaf(nodePath, rawText, leafValue) {
	if (nodePath == "ok") { apiOk = leafValue; apiOkSeen = 1; return; }
	if (nodePath == "error") { apiError = leafValue; return; }
	if (nodePath == "channel.id") { channelSeen = 1; return; }
	if (nodePath == "channel.is_im") { isIm = leafValue; return; }
	if (nodePath == "channel.user") { counterpartyId = leafValue; return; }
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
	if (substr(scanText, scanPos, 1) == "}") { scanPos++; return; }
	while (1) {
		skipWhitespace()
		keyName = parseString()
		skipWhitespace()
		scanPos++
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
	scanPos++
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
	if (apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: Slack API call failed: ok:false%s\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 1
	}
	# COULD-NOT-PARSE, distinct from "parsed fine, no counterparty to
	# report". Every real conversations.info response carries an `ok` key
	# and a channel object, so reaching END with neither means the input
	# was not the JSON this script parses -- a truncated body, an HTML
	# error page, an empty read. Without this, all three would print
	# nothing and be indistinguishable from a channel that legitimately
	# has no single counterparty.
	if (!apiOkSeen && !channelSeen) {
		printf("⛔ ERROR: could not parse Slack conversations.info response: no `ok` key and no channel object -- input was not a parseable API response (truncated body, error page, or empty read), not a conversation without a counterparty\n") > "/dev/stderr"
		exit 1
	}

	# Positive tests on presence, both of them: a DM says so with
	# is_im:true AND carries the party in channel.user. A conversation
	# missing either one prints nothing at all, which is what the caller
	# renders as "no single counterparty" -- never a guess drawn from
	# somewhere else in the payload.
	if (isIm == "true" && counterpartyId != "") print counterpartyId
}
