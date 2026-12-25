#!/usr/bin/env awk

# Every message a Wait shows carries the address a reply to it belongs at, `[reply-to: <driver>:<conversation>:<ts>]`, on the message's own
# head line, right after the two fields every reader already parses (<ts> | <user> |). ONE mechanism for every source kind: the
# conversation is read from the rendering where the rendering names it (`# in <conversation>` of a person's direct conversations,
# `# replies to your post <conversation>:<ts>`, `# via <source>` of the session thread), and from the source itself otherwise
# (-v conversationId=). The address is the message's own ts, except for a source that IS one thread: there every message answers in that
# thread, so the thread's ts (-v threadTs=) is the address for all of them.
#
# Why it exists: a message shown without an address is answered at the top of the conversation, not in the thread it belongs to,
# and the person it was for never sees it where he was reading. The rendering carries a `thread_ts` for a reply but the conversation
# of the read, never the two together, so the address is decided here, once, by the one reader that knows both.
#
# The address is the message's communication id, the full pointer of  ruling, so a reply pasted from it is a

# Wait source as it stands. Its form is built once, by AgentsToolsCommsChannelMessageId (AgentsTools.CommsChannel.decl.include).
#
# Read on stdin, printed on stdout, every line kept in its place. A head whose conversation is unknown is printed as it stands:
# an address is never invented.

function addressOf(tsText,   targetText, serviceName) {
	targetText = (threadTs != "") ? threadTs : tsText ;
	if (conversationId == "") { return "" ; }
	serviceName = serviceOf(sourceKind) ;
	if (serviceName == "") { return "" ; }
	return " [reply-to: " serviceName ":" conversationId ":" targetText "]" ;
}

# The driver of the source's own read: every source kind that is a Slack read answers it, whatever the Wait calls that source.
# A kind of no comms driver (file, process, board, inbox, wake) carries no address.
function serviceOf(sourceKind,   wordText) {
	wordText = sourceKind ;
	sub(/:.*$/, "", wordText) ;
	if (wordText == "slack" || wordText == "channel" || wordText == "thread" || wordText == "dms" || wordText == "mentions" || wordText == "replies" || wordText == "ask" || wordText == "chat") { return "slack" ; }
	return "" ;
}

# A source named as a target, `<channel>:<ts>`, with the `:conversation` form and a `client:` marker taken off first.
# A source that names a bare channel -- `<channel>`, or an alias the caller resolved and gave as `-v conversationId=` -- is that
# conversation for every message in it: each answers at its own ts there, a reply in the thread it names.
function fromTarget(targetText,   restText, colonAt) {
	restText = targetText ;
	if (index(restText, sourceKind ":") == 1) { restText = substr(restText, length(sourceKind) + 2) ; }
	sub(/:conversation$/, "", restText) ;
	if (restText ~ /^client:/) { restText = substr(restText, 8) ; }
	colonAt = 0 ;
	for (scanAt = length(restText) ; scanAt >= 1 ; scanAt--) { if (substr(restText, scanAt, 1) == ":") { colonAt = scanAt ; break ; } }
	if (colonAt == 0) { if (conversationId == "" && restText ~ /^[CDG][A-Z0-9]+$/) { conversationId = restText ; } threadTs = "" ; return ; }
	conversationId = substr(restText, 1, colonAt - 1) ;
	threadTs = (sourceKind == "slack") ? substr(restText, colonAt + 1) : "" ;
}

BEGIN {
	if (sourceName != "") { fromTarget(sourceName) ; }
	while ( ( getline lineText ) > 0 ) {
		## A marker naming both, `# in <conversation>:<thread>`, is an ask addressed to the member: it answers in that thread, so
		## the two parts are taken apart here. Read whole, the pair made an address of three parts, which names no message at all.
		if (lineText ~ /^# in /) {
			restText = substr(lineText, 6) ; colonAt = index(restText, ":") ;
			conversationId = (colonAt > 0) ? substr(restText, 1, colonAt - 1) : restText ;
			threadTs = (colonAt > 0 && sourceKind == "slack") ? substr(restText, colonAt + 1) : "" ;
			print lineText ; continue ;
		}
		if (lineText ~ /^# replies to your post /) {
			restText = substr(lineText, 24) ;
			colonAt = 0 ;
			for (scanAt = length(restText) ; scanAt >= 1 ; scanAt--) { if (substr(restText, scanAt, 1) == ":") { colonAt = scanAt ; break ; } }
			conversationId = (colonAt > 0) ? substr(restText, 1, colonAt - 1) : "" ;
			threadTs = (colonAt > 0) ? substr(restText, colonAt + 1) : "" ;
			print lineText ;
			continue ;
		}
		if (lineText ~ /^# via /) { fromTarget(substr(lineText, 7)) ; print lineText ; continue ; }
		if (lineText ~ /^[0-9]+\.[0-9]+ \| / && match(lineText, /^[0-9]+\.[0-9]+ \| [^|]* \|/)) {
			tsText = lineText ;
			sub(/ .*$/, "", tsText) ;
			headEnd = RLENGTH ;
			## A reply that names its thread answers in it: the rendering's own `[thread-reply of <ts>]` says so.
			threadOf = "" ;
			if (match(lineText, /\[thread-reply of [0-9]+\.[0-9]+\]/)) { threadOf = substr(lineText, RSTART + 17, RLENGTH - 18) ; }
			savedThread = threadTs ;
			if (threadOf != "") { threadTs = threadOf ; }
			markText = addressOf(tsText) ;
			threadTs = savedThread ;
			if (markText != "") { print substr(lineText, 1, headEnd) markText substr(lineText, headEnd + 1) ; continue ; }
		}
		print lineText ;
	}
}
