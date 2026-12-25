#!/usr/bin/env awk
# Takes one `search.messages` JSON response on stdin, run under LC_ALL=C, and -v cutoffTs=<epoch>, required: matches with an older ts are dropped.
# -v searchMode=lines, the default, gives `<ts> | <user> |<marks> <text>` per in-range match, oldest first, the text on one line. -v channelMark=1 adds `[in <id>]` to the marks.
# -v searchMode=meta gives SEARCH_TOTAL, SEARCH_PAGE, SEARCH_PAGES, PAGE_MATCH_COUNT, PAGE_EXPECTED_COUNT, PAGE_IN_RANGE_COUNT, PAGE_THREAD_REPLIES and PAGE_OLDEST_TS (cutoff not applied), as KEY=value lines.
# A match has no thread_ts of its own: it is read from the permalink's query. A match whose parent ts equals its own is the parent, and any other is marked `[thread-reply of <parent-ts>]`.
# Exit 0 when a match survived the cutoff, 3 when none did, 1 when the input is no search.messages response or Slack answered ok:false.

BEGIN {
	jfLibrary = 1
	jfLax = 1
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

## The conversation a permalink is in: the id after `/archives/`, empty where the link names none.
function permalinkChannel(linkText,   archiveAt, restText, slashAt) {
	archiveAt = index(linkText, "/archives/")
	if (archiveAt == 0) return ""
	restText = substr(linkText, archiveAt + 10)
	slashAt = index(restText, "/")
	return (slashAt > 0) ? substr(restText, 1, slashAt - 1) : ""
}

## The `thread_ts` of one permalink, by equality on the split query name, empty where it carries none.
function permalinkThreadTs(linkText,   queryString, questionAt, pairCount, pairList, loopAt, eqAt, pairName) {
	questionAt = index(linkText, "?")
	if (questionAt == 0) return ""
	queryString = substr(linkText, questionAt + 1)
	pairCount = split(queryString, pairList, "&")
	for (loopAt = 1; loopAt <= pairCount; loopAt++) {
		eqAt = index(pairList[loopAt], "=")
		if (eqAt == 0) continue
		pairName = substr(pairList[loopAt], 1, eqAt - 1)
		if (pairName == "thread_ts") return substr(pairList[loopAt], eqAt + 1)
	}
	return ""
}

## A text with every Slack date token `<!date^<epoch>^<token string>|<fallback>>` as its fallback text, a copy of sldFallbacks in AgentsSlackDate.awk.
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

## The four leaves of a match this reader reports, plus the envelope's ok, error and paging counters.
function jfNodeHook(nodePath, nodeType, nodeValue, fromPos, toPos,   matchIndex, restText, afterIdx) {
	if (nodePath == "ok") { apiOk = nodeValue; apiOkSeen = 1; return; }
	if (nodePath == "error") { apiError = nodeValue; return; }
	if (nodePath == "messages.total") { searchTotal = nodeValue; return; }
	if (nodePath == "messages.paging.page") { searchPage = nodeValue; return; }
	if (nodePath == "messages.paging.pages") { searchPages = nodeValue; return; }
	if (nodePath == "messages.paging.count") { searchPerPage = nodeValue; return; }

	if (index(nodePath, "messages.matches.") != 1) return
	restText = substr(nodePath, length("messages.matches.") + 1)
	matchIndex = restText
	sub(/\..*/, "", matchIndex)
	if (matchIndex !~ /^[0-9]+$/) return
	if (matchIndex + 1 > matchCount) matchCount = matchIndex + 1

	if (index(restText, matchIndex ".") != 1) return
	afterIdx = substr(restText, length(matchIndex) + 2)

	if (afterIdx == "ts") { tsOf[matchIndex] = nodeValue; return; }
	if (afterIdx == "text") { textOf[matchIndex] = nodeValue; return; }
	if (afterIdx == "permalink") { linkOf[matchIndex] = nodeValue; return; }
	## `user` is a user id and `username` is the fallback for a bot-posted match, never an overwrite of an id.
	if (afterIdx == "user") { userOf[matchIndex] = nodeValue; return; }
	if (afterIdx == "username" && !(matchIndex in userOf)) { userOf[matchIndex] = nodeValue; return; }
}

## The whole input is walked once, never by line, so a pretty-printed body parses like a single-line one.
{ jfDocLine($0) ; docSeen = 1 ; }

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

	jfDocConsume()

	if (apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: AgentsSlackSearchMatches.awk: Slack API call failed: ok:false%s\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 1
	}
	## No `ok` at all means the input is no API response body, never a clean "no matches".
	if (!apiOkSeen) {
		print "⛔ ERROR: AgentsSlackSearchMatches.awk: the input carried no `ok` field, so it is not a Slack API response body. It has NOT been read as an empty result." > "/dev/stderr"
		exit 1
	}

	inRange = 0
	threadReplies = 0
	oldestTs = ""
	for (loopAt = 0; loopAt < matchCount; loopAt++) {
		if (!(loopAt in tsOf)) continue
		if (oldestTs == "" || tsOf[loopAt] + 0 < oldestTs + 0) oldestTs = tsOf[loopAt]
		if (tsOf[loopAt] + 0 < cutoffTs + 0) continue
		keptIndex[inRange] = loopAt
		inRange++
		parentTs = (loopAt in linkOf) ? permalinkThreadTs(linkOf[loopAt]) : ""
		parentOf[loopAt] = parentTs
		if (parentTs != "" && parentTs != tsOf[loopAt]) threadReplies++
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

	## Matches arrive newest-first and are printed oldest-first, as AgentsSlackMessagesFormat.awk prints.
	for (keepAt = inRange - 1; keepAt >= 0; keepAt--) {
		loopAt = keptIndex[keepAt]
		matchText = (loopAt in textOf) ? dateFallbacks(textOf[loopAt]) : ""
		gsub(/\n/, " ", matchText)
		gsub(/\r/, " ", matchText)
		## The mark goes ahead of the text, and a text that starts with one goes one space in.
		matchMarks = ""
		## -v channelMark=1: the conversation of the match ahead of the rest, `[in <id>]`, for a search over every conversation.
		if (channelMark == "1" && (loopAt in linkOf) && permalinkChannel(linkOf[loopAt]) != "") matchMarks = sprintf(" [in %s]", permalinkChannel(linkOf[loopAt]))
		if (parentOf[loopAt] != "" && parentOf[loopAt] != tsOf[loopAt]) {
			matchMarks = matchMarks sprintf(" [thread-reply of %s]", parentOf[loopAt])
		}
		if (index(matchText, "[thread-reply of ") == 1) matchText = " " matchText
		print sprintf("%s | %s |%s %s", tsOf[loopAt], (loopAt in userOf ? userOf[loopAt] : "?"), matchMarks, matchText)
	}
	exit (inRange > 0 ? 0 : 3)
}
