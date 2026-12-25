#!/usr/bin/env awk

# Parses ONE `search.messages` JSON response (fed on stdin, run under
# LC_ALL=C for byte safety) and reports that page's matches -- the reader
# --slack-search-messages uses, and the only thing in this package that
# understands search's own `messages.matches[]` envelope.
#
# WHY A SEPARATE READER, and not one of the two that already exist. Neither
# fits, and neither was bent to fit:
#   - sh-lib/slack/AgentsSlackMessagesFormat.awk is anchored on `messages.<idx>.`,
#     the flat array conversations.history/conversations.replies return.
#     search.messages nests its own array one level deeper, at
#     `messages.matches.<idx>.`, so that formatter reads nothing at all here.
#     Re-anchoring it would have made one file serve two response shapes that
#     Slack does not promise to keep alike.
#   - sh-lib/comms/AgentsSlackJsonField.awk reads ONE fully-qualified scalar path by
#     equality and cannot enumerate an array of unknown length. Driving it from
#     a shell loop would mean one process, and one full re-parse of a
#     hundred-match payload, per field per match.
# Same reasoning that put AgentsSlackConversationCounterparty.awk beside them:
# a new response shape gets its own reader on the shared engine, never a
# pattern match over raw JSON.
#
# THE PARENT THREAD TS IS NOT A TOP-LEVEL FIELD ON A MATCH, and that is the one
# fact this reader exists to recover. A `search.messages` match object carries
# no `thread_ts` of its own -- verified against real responses from this
# workspace. The only place the parent's ts appears is inside the match's own
# `permalink`, as a query parameter:
#     https://<team>.slack.com/archives/C.../p1786394209731199?thread_ts=1786394109.813549&cid=C...
# So the permalink is parsed here, and it is parsed as a URL: the JSON is walked
# structurally by the engine below, the permalink arrives as a decoded scalar
# string, and only then is its query string split on the literal `?`/`&`/`=`
# delimiters that define it. Nothing anywhere reaches into the raw JSON body
# with a pattern -- a greedy BRE reading the "last thread_ts in the payload" is
# precisely the class of bug AgentsSlackJsonField.awk's own header documents,
# and it would be an especially easy one to reintroduce here, where every one of
# a hundred matches carries a thread_ts-bearing permalink.
#
# A match whose parent ts EQUALS its own ts is the thread's parent, not a reply
# -- Slack writes the parent's permalink with `thread_ts` set to the parent
# itself. Told apart by that positive comparison, never by assuming a
# thread_ts-bearing permalink means "reply".
#
# Parsing engine (skipWhitespace/hex2dec/utf8enc/parseString/parseValue/parseObject/
# parseArray) is copied verbatim from sh-lib/slack/AgentsSlackMessagesFormat.awk,
# which copied it in turn from myx.common's agentMcpJsonParseRequest.awk --
# same recursive-descent JSON parser, only the leaf-emission logic differs.
#
# Options:
#   -v cutoffTs=<epoch>  REQUIRED. Matches with `ts` STRICTLY OLDER than this are
#                      dropped. The caller over-fetches on purpose -- Slack's
#                      own `after:` operator is day-granular and exclusive, so
#                      the query asks for a wider window than the caller wants
#                      and this is where the real, sub-second boundary is
#                      applied. See the op's own arm for that reasoning.
#   -v searchMode=lines      Default. One line per in-range match, oldest first.
#   -v searchMode=meta       That page's own counters instead, as `KEY=value` lines.
#   -v channelMark=1   Each line marks its match's conversation, `[in <id>]`, ahead of any thread mark (a search over every conversation).
#
# `searchMode=lines` output, one line per match:
#     <ts> | <user> | <text>
# and, only for a match that is a reply inside a thread, with this reader's own
# mark AHEAD of the text:
#     <ts> | <user> | [thread-reply of <parent-ts>] <text>
# The three-column shape and the bracket annotation ahead of the text are
# AgentsSlackMessagesFormat.awk's own established output shape, not a new one
# invented here -- that file prints `[reactions: ...]` and `[thread: ...]` the
# same way, so a downstream reader splitting on " | " keeps working unchanged.
# AHEAD AND NOT AFTER, because after the text the mark stood where the text
# itself ends: a message outside any thread whose text ended with those words
# read as a reply inside the thread they named -- a pasted search line does
# that honestly. Ahead of the text, the mark's place holds this reader's word
# only: text that itself STARTS with `[thread-reply of ` is printed one space
# in, the way AgentsSlackMessagesFormat.awk prints a head-shaped line of text.
#
# A match's text may legitimately contain newlines, and a format whose whole
# promise is one line per match cannot carry them. INTERIOR newlines are
# flattened to single spaces, so a multi-line message stays one output record.
# The full, unflattened text is what `--raw` is for.
#
# `searchMode=meta` output, always all of these keys, always in this order:
#   SEARCH_TOTAL=        matches Slack reports for the whole query, all pages
#   SEARCH_PAGE=         which page this response is
#   SEARCH_PAGES=        how many pages the query has in total
#   PAGE_MATCH_COUNT=    matches carried by THIS response
#   PAGE_EXPECTED_COUNT= how many Slack itself says a full page holds, i.e. the
#                        per-page size the query asked for. On any page but the
#                        last, a PAGE_MATCH_COUNT below this is a SHORT BODY --
#                        a truncated read, not a small page -- and the caller
#                        fails loud on it rather than reporting the missing
#                        matches as absent.
#   PAGE_IN_RANGE_COUNT= how many of them survived the cutoff
#   PAGE_THREAD_REPLIES= how many of those are replies inside a thread
#   PAGE_OLDEST_TS=      the oldest ts on this page, cutoff NOT applied
#                        (empty when the page carried no match). The caller
#                        compares it against the cutoff to decide whether the
#                        next page can still hold anything in range.
#
# Exit status -- the answer to the caller's question, never Slack's own ok flag
# restated (see AgentsTools.MemberCommsSlack.decl.include's own header rule):
#   rc 0  parsed, and at least one match survived the cutoff.
#   rc 3  parsed fine, and NO match survived the cutoff. A real, positive
#         answer -- this page holds nothing in range -- and deliberately not
#         rc 0, so a caller cannot read absence as presence by ignoring status.
#         `searchMode=meta` returns it identically, so both modes agree.
#   rc 1  the input is not a parseable search.messages response, or Slack
#         answered ok:false. Nothing is known about presence or absence.

BEGIN {
	matchCount = 0
	apiOk = "true"
	apiOkSeen = 0
	apiError = ""
	docSeen = 0
	searchTotal = ""
	searchPage = ""
	searchPages = ""
	searchPerPage = ""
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

## Pulls `thread_ts` out of ONE permalink, treating it as the URL it is: split
## off the query string at the first `?`, then walk the `&`-separated pairs and
## compare each pair's NAME by equality against `thread_ts`. Equality on the
## split name, not a search for the substring "thread_ts=" anywhere in the URL,
## so a future parameter named e.g. `parent_thread_ts` can never be mistaken for
## this one. Returns "" when the permalink carries no such parameter, which is
## the normal shape for a message that is not in a thread at all.
## The conversation a permalink is in: the id after `/archives/`, empty where the link names none.
function permalinkChannel(linkText,   archiveAt, restText, slashAt) {
	archiveAt = index(linkText, "/archives/")
	if (archiveAt == 0) return ""
	restText = substr(linkText, archiveAt + 10)
	slashAt = index(restText, "/")
	return (slashAt > 0) ? substr(restText, 1, slashAt - 1) : ""
}

function permalinkThreadTs(linkText,   queryText, queryMark, pairCount, pairList, loopIndex, equalsAt, pairName) {
	queryMark = index(linkText, "?")
	if (queryMark == 0) return ""
	queryText = substr(linkText, queryMark + 1)
	pairCount = split(queryText, pairList, "&")
	for (loopIndex = 1; loopIndex <= pairCount; loopIndex++) {
		equalsAt = index(pairList[loopIndex], "=")
		if (equalsAt == 0) continue
		pairName = substr(pairList[loopIndex], 1, equalsAt - 1)
		if (pairName == "thread_ts") return substr(pairList[loopIndex], equalsAt + 1)
	}
	return ""
}

## A text with every Slack date token in it, `<!date^<epoch>^<token string>|<fallback>>`,
## as its fallback text: what a reader of these lines can use, where the raw control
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

## Only the four leaves this reader actually reports, plus the envelope's own
## ok/error and paging counters. Everything else in a match object -- score,
## iid, blocks, team -- is deliberately not collected.
function emitLeaf(nodePath, rawText, leafValue,   itemIndex, restText, afterIdx) {
	if (nodePath == "ok") { apiOk = leafValue; apiOkSeen = 1; return; }
	if (nodePath == "error") { apiError = leafValue; return; }
	if (nodePath == "messages.total") { searchTotal = leafValue; return; }
	if (nodePath == "messages.paging.page") { searchPage = leafValue; return; }
	if (nodePath == "messages.paging.pages") { searchPages = leafValue; return; }
	if (nodePath == "messages.paging.count") { searchPerPage = leafValue; return; }

	if (index(nodePath, "messages.matches.") != 1) return
	restText = substr(nodePath, length("messages.matches.") + 1)
	itemIndex = restText
	sub(/\..*/, "", itemIndex)
	if (itemIndex !~ /^[0-9]+$/) return
	if (itemIndex + 1 > matchCount) matchCount = itemIndex + 1

	if (index(restText, itemIndex ".") != 1) return
	afterIdx = substr(restText, length(itemIndex) + 2)

	if (afterIdx == "ts") { tsOf[itemIndex] = leafValue; return; }
	if (afterIdx == "text") { textOf[itemIndex] = leafValue; return; }
	if (afterIdx == "permalink") { linkOf[itemIndex] = leafValue; return; }
	## `user` is a real user id; `username` is the display name search returns
	## beside it. A bot-posted match may carry only the latter, so it is the
	## fallback -- and only ever a fallback, never an overwrite of a real id.
	if (afterIdx == "user") { userOf[itemIndex] = leafValue; return; }
	if (afterIdx == "username" && !(itemIndex in userOf)) { userOf[itemIndex] = leafValue; return; }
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

## The WHOLE input is accumulated and parsed once, never line by line: a
## pretty-printed body must parse exactly like the single-line one Slack sends
## today, and picking a line is the same class of accident as picking a match.
{ docText = docText $0 "\n"; docSeen = 1 ; }

END {
	if (cutoffTs == "") {
		print "⛔ ERROR: AgentsSlackSearchMatches.awk: -v cutoffTs=<epoch> is required -- without it there is no boundary to apply and every match would be reported as in range." > "/dev/stderr"
		exit 1
	}
	if (searchMode == "") searchMode = "lines"
	if (searchMode != "lines" && searchMode != "meta") {
		printf("⛔ ERROR: AgentsSlackSearchMatches.awk: -v searchMode must be 'lines' or 'meta', got: %s\n", searchMode) > "/dev/stderr"
		exit 1
	}
	if (!docSeen) {
		print "⛔ ERROR: AgentsSlackSearchMatches.awk: empty input -- no search.messages response was read, so nothing is known about presence or absence of matches." > "/dev/stderr"
		exit 1
	}

	scanText = docText
	scanLen = length(scanText)
	scanPos = 1
	parseValue("")

	if (apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: AgentsSlackSearchMatches.awk: Slack API call failed: ok:false%s\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 1
	}
	## A body that carried no `ok` at all is not a search.messages response --
	## an HTML error page or a truncated read reaches here otherwise and would
	## be reported as a clean "no matches".
	if (!apiOkSeen) {
		print "⛔ ERROR: AgentsSlackSearchMatches.awk: the input carried no `ok` field, so it is not a Slack API response body. It has NOT been read as an empty result." > "/dev/stderr"
		exit 1
	}

	inRange = 0
	threadReplies = 0
	oldestTs = ""
	for (loopIndex = 0; loopIndex < matchCount; loopIndex++) {
		if (!(loopIndex in tsOf)) continue
		if (oldestTs == "" || tsOf[loopIndex] + 0 < oldestTs + 0) oldestTs = tsOf[loopIndex]
		if (tsOf[loopIndex] + 0 < cutoffTs + 0) continue
		keepIndex[inRange] = loopIndex
		inRange++
		parentTs = (loopIndex in linkOf) ? permalinkThreadTs(linkOf[loopIndex]) : ""
		parentOf[loopIndex] = parentTs
		if (parentTs != "" && parentTs != tsOf[loopIndex]) threadReplies++
	}

	if (searchMode == "meta") {
		printf("SEARCH_TOTAL=%s\n", searchTotal)
		printf("SEARCH_PAGE=%s\n", searchPage)
		printf("SEARCH_PAGES=%s\n", searchPages)
		printf("PAGE_MATCH_COUNT=%d\n", matchCount)
		printf("PAGE_EXPECTED_COUNT=%s\n", searchPerPage)
		printf("PAGE_IN_RANGE_COUNT=%d\n", inRange)
		printf("PAGE_THREAD_REPLIES=%d\n", threadReplies)
		printf("PAGE_OLDEST_TS=%s\n", oldestTs)
		exit (inRange > 0 ? 0 : 3)
	}

	## Slack returns search matches newest-first under sort_dir=desc; print
	## oldest-first, the same chronological direction
	## AgentsSlackMessagesFormat.awk prints in, so the two ops read alike.
	for (keepAt = inRange - 1; keepAt >= 0; keepAt--) {
		loopIndex = keepIndex[keepAt]
		matchText = (loopIndex in textOf) ? dateFallbacks(textOf[loopIndex]) : ""
		gsub(/\n/, " ", matchText)
		gsub(/\r/, " ", matchText)
		## The mark goes ahead of the text, and text that starts with one goes one
		## space in: what stands in the mark's place is this reader's word only.
		annotationText = ""
		## -v channelMark=1: the conversation of the match ahead of the rest, `[in <id>]`, for a search over every conversation.
		if (channelMark == "1" && (loopIndex in linkOf) && permalinkChannel(linkOf[loopIndex]) != "") annotationText = sprintf(" [in %s]", permalinkChannel(linkOf[loopIndex]))
		if (parentOf[loopIndex] != "" && parentOf[loopIndex] != tsOf[loopIndex]) {
			annotationText = annotationText sprintf(" [thread-reply of %s]", parentOf[loopIndex])
		}
		if (index(matchText, "[thread-reply of ") == 1) matchText = " " matchText
		print sprintf("%s | %s |%s %s", tsOf[loopIndex], (loopIndex in userOf ? userOf[loopIndex] : "?"), annotationText, matchText)
	}
	exit (inRange > 0 ? 0 : 3)
}
