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
	## `user` is a real user id; `username` is the display name search returns
	## beside it. A bot-posted match may carry only the latter, so it is the
	## fallback -- and only ever a fallback, never an overwrite of a real id.
	if (afterIdx == "user") { userOf[matchIndex] = nodeValue; return; }
	if (afterIdx == "username" && !(matchIndex in userOf)) { userOf[matchIndex] = nodeValue; return; }
}

## The WHOLE input is walked once, never line by line: a
## pretty-printed body must parse exactly like the single-line one Slack sends
## today, and picking a line is the same class of accident as picking a match.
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

	## Slack returns search matches newest-first under sort_dir=desc; print
	## oldest-first, the same chronological direction
	## AgentsSlackMessagesFormat.awk prints in, so the two ops read alike.
	for (keepAt = inRange - 1; keepAt >= 0; keepAt--) {
		loopAt = keptIndex[keepAt]
		matchText = (loopAt in textOf) ? dateFallbacks(textOf[loopAt]) : ""
		gsub(/\n/, " ", matchText)
		gsub(/\r/, " ", matchText)
		## The mark goes ahead of the text, and text that starts with one goes one
		## space in: what stands in the mark's place is this reader's word only.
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
