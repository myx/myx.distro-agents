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
# read in sh-lib/questions/AgentsTools.Escalation.decl.include, and the Wait thread
# probe in sh-lib/wait/AgentsTools.MemberWait.decl.include. NOT --intern-op-sweep-input-scan,
# which never invokes this file -- that op feeds AgentsSessionContextCommsItems.awk.
#
# agentMcpJsonParseRequest.awk; only the leaf-emission logic differs. Not a
# general-purpose formatter: only understands the flat messages[] array
# shape Slack's own API actually returns.

BEGIN { msgCount = 0; apiOk = "true"; apiOkSeen = 0; jfLibrary = 1 ; jfLax = 1 ; }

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
	return (textValue ~ /^\[(sender|tracking|session|subtype|reactions|thread|file|voice): /) ? " " textValue : textValue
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
function jfNodeHook(nodePath, nodeType, nodeValue, fromPos, toPos,   msgIndex, restPath, afterIdx, afterReactions, subIndex, afterJ, jNum) {
	if (nodePath == "ok") { apiOk = nodeValue; apiOkSeen = 1; return; }
	if (nodePath == "error") { apiError = nodeValue; return; }
	if (index(nodePath, "messages.") != 1) return
	restPath = substr(nodePath, length("messages.") + 1)
	msgIndex = restPath
	sub(/\..*/, "", msgIndex)
	if (msgIndex !~ /^[0-9]+$/) return
	if (msgIndex + 1 > msgCount) msgCount = msgIndex + 1

	if (restPath == msgIndex ".ts") { tsOf[msgIndex] = nodeValue; return; }
	if (restPath == msgIndex ".user") { userOf[msgIndex] = nodeValue; return; }
	if (restPath == msgIndex ".bot_id" && !(msgIndex in userOf)) { userOf[msgIndex] = nodeValue; return; }
	if (restPath == msgIndex ".text") { textOf[msgIndex] = nodeValue; return; }

	## Everything below is nested under messages.<msgIndex>. -- pull off that
	## prefix once, then match the remaining sub-path.
	if (index(restPath, msgIndex ".") != 1) return
	afterIdx = substr(restPath, length(msgIndex) + 2)

	if (afterIdx == "subtype") { subtypeOf[msgIndex] = nodeValue; return; }
	if (afterIdx == "reply_count") { replyCountOf[msgIndex] = nodeValue; return; }
	if (afterIdx == "latest_reply") { latestReplyOf[msgIndex] = nodeValue; return; }
	## `chat.postMessage`'s own `metadata.event_payload.sender` field, present
	## only when the sender asked for it and the read asked `include_all_metadata`
	## back. Absent for every message that carries neither, so this adds nothing
	## to a rendering with no such message.
	if (afterIdx == "metadata.event_payload.sender") { senderOf[msgIndex] = nodeValue; return; }
	## S27.8: the run that wrote a tooling message, and the run it was for. They are what lets one run
	## of a member dismiss another run of that member, and never itself.
	if (afterIdx == "metadata.event_payload.author_run") { authorRunOf[msgIndex] = nodeValue; return; }
	if (afterIdx == "metadata.event_payload.addressee_run") { addresseeRunOf[msgIndex] = nodeValue; return; }
	## The tooling's own tracking posts (AgentsTools.InternOpEventTrackPost.exec.include, the session root) carry `event_payload.tracking`, the kind of the
	## post: a reader that decides whether something is input tells them by this annotation, `[tracking: <kind>]`, never by their text.
	if (afterIdx == "metadata.event_payload.tracking") { trackingOf[msgIndex] = nodeValue; return; }
	## and the spawn id of the session it belongs to, `[session: <id>]`, which says whose launch it is (AgentsTools.TrackingDrop.decl.include).
	if (afterIdx == "metadata.event_payload.session") { sessionOf[msgIndex] = nodeValue; return; }
	## The body of an event-track post is in its blocks, its `text` only the line a notification shows: the text leaves of its blocks are
	## kept, a block to a line, and stand in for its text (below), so a read of a tooling thread carries what it says. A `tooling` send keeps
	## its own text, whole, with the header `→ *_member_*.` the readers parse (AgentsTrackingDrop.awk, AgentsSessionChatImport.awk).
	if (index(afterIdx, "blocks.") == 1 && afterIdx ~ /\.text$/) {
		subIndex = substr(afterIdx, length("blocks.") + 1)
		sub(/\..*/, "", subIndex)
		if (subIndex !~ /^[0-9]+$/) return
		if (msgIndex in blockTextOf) blockTextOf[msgIndex] = blockTextOf[msgIndex] ((blockLastOf[msgIndex] != subIndex) ? "\n" : " ")
		blockTextOf[msgIndex] = blockTextOf[msgIndex] nodeValue
		blockLastOf[msgIndex] = subIndex
		return
	}
	## A message's files (Slack's files[]): each said on the head line as `[file: <id> <name> (<size> bytes, <type>)]`, so a reader and
	## the comms cache know it carried one; the id is what --slack-file-info takes.
	if (index(afterIdx, "files.") == 1) {
		afterReactions = substr(afterIdx, length("files.") + 1)
		subIndex = afterReactions
		sub(/\..*/, "", subIndex)
		if (subIndex !~ /^[0-9]+$/) return
		jNum = subIndex + 0
		if (!(msgIndex in fileCountPerMsg) || jNum + 1 > fileCountPerMsg[msgIndex]) fileCountPerMsg[msgIndex] = jNum + 1
		afterJ = substr(afterReactions, length(subIndex) + 2)
		if (afterJ == "id") fileIdOf[msgIndex, subIndex] = nodeValue
		else if (afterJ == "name") fileNameOf[msgIndex, subIndex] = nodeValue
		else if (afterJ == "size") fileSizeOf[msgIndex, subIndex] = nodeValue
		else if (afterJ == "mimetype") fileTypeOf[msgIndex, subIndex] = nodeValue
		return
	}
	## A message's attachments (Slack's attachments[]): a shared or quoted message arrives as one, its text here and the message it
	## shares in from_url. Each is said on the head line as `[quoted: slack:<channel>:<ts>] <text>`, so a reader sees the question a
	## "do we have an answer yet?" is about, and the thread it lives in.
	if (index(afterIdx, "attachments.") == 1) {
		afterReactions = substr(afterIdx, length("attachments.") + 1)
		subIndex = afterReactions
		sub(/\..*/, "", subIndex)
		if (subIndex !~ /^[0-9]+$/) return
		jNum = subIndex + 0
		if (!(msgIndex in attachCountPerMsg) || jNum + 1 > attachCountPerMsg[msgIndex]) attachCountPerMsg[msgIndex] = jNum + 1
		afterJ = substr(afterReactions, length(subIndex) + 2)
		if (afterJ == "text") attachTextOf[msgIndex, subIndex] = nodeValue
		else if (afterJ == "from_url" || afterJ == "original_url") { if (!((msgIndex, subIndex) in attachUrlOf) || afterJ == "from_url") attachUrlOf[msgIndex, subIndex] = nodeValue ; }
		return
	}
	if (index(afterIdx, "reactions.") == 1) {
		afterReactions = substr(afterIdx, length("reactions.") + 1)
		subIndex = afterReactions
		sub(/\..*/, "", subIndex)
		if (subIndex !~ /^[0-9]+$/) return
		jNum = subIndex + 0
		if (!(msgIndex in reactionCountPerMsg) || jNum + 1 > reactionCountPerMsg[msgIndex]) reactionCountPerMsg[msgIndex] = jNum + 1
		afterJ = substr(afterReactions, length(subIndex) + 2)
		if (afterJ == "name") reactionNameOf[msgIndex, subIndex] = nodeValue
		else if (afterJ == "count") reactionCountOf[msgIndex, subIndex] = nodeValue
		else if (index(afterJ, "users.") == 1) {
			if ((msgIndex, subIndex) in reactionUsersOf) reactionUsersOf[msgIndex, subIndex] = reactionUsersOf[msgIndex, subIndex] "," nodeValue
			else reactionUsersOf[msgIndex, subIndex] = nodeValue
		}
		return
	}
}

{ jfConsumeText($0) ; }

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
		msgAt = orderOf[emitPos]
		headAnnotations = ""

		## S27.8: BOTH RUNS, on a message from the tooling, printed where the head's own annotations go
		## so the dismissal matcher reads them beside the sender it already reads.
		if (msgAt in authorRunOf) headAnnotations = headAnnotations sprintf(" [author-run: %s]", authorRunOf[msgAt])
		if (msgAt in addresseeRunOf) headAnnotations = headAnnotations sprintf(" [addressee-run: %s]", addresseeRunOf[msgAt])
		if (msgAt in senderOf) headAnnotations = headAnnotations sprintf(" [sender: %s]", senderOf[msgAt])
		if (msgAt in trackingOf) headAnnotations = headAnnotations sprintf(" [tracking: %s]", trackingOf[msgAt])
		if (msgAt in sessionOf) headAnnotations = headAnnotations sprintf(" [session: %s]", sessionOf[msgAt])
		if (msgAt in subtypeOf) headAnnotations = headAnnotations sprintf(" [subtype: %s]", subtypeOf[msgAt])

		if (msgAt in reactionCountPerMsg) {
			for (subAt = 0; subAt < reactionCountPerMsg[msgAt]; subAt++) {
				rName = ((msgAt, subAt) in reactionNameOf) ? reactionNameOf[msgAt, subAt] : "?"
				rCount = ((msgAt, subAt) in reactionCountOf) ? reactionCountOf[msgAt, subAt] : "?"
				rUsers = ((msgAt, subAt) in reactionUsersOf) ? reactionUsersOf[msgAt, subAt] : "?"
				headAnnotations = headAnnotations sprintf(" [reactions: %s x%s (%s)]", rName, rCount, rUsers)
			}
		}

		if ((msgAt in replyCountOf) && replyCountOf[msgAt] + 0 > 0) {
			headAnnotations = headAnnotations sprintf(" [thread: %s replies, latest at %s]", \
				replyCountOf[msgAt], (msgAt in latestReplyOf ? latestReplyOf[msgAt] : "?"))
		}

		if (msgAt in fileCountPerMsg) {
			for (subAt = 0; subAt < fileCountPerMsg[msgAt]; subAt++) {
				if (!((msgAt, subAt) in fileIdOf)) continue
				fName = ((msgAt, subAt) in fileNameOf) ? fileNameOf[msgAt, subAt] : "?"
				gsub(/[\]\n]/, "_", fName)
				headAnnotations = headAnnotations sprintf(" [file: %s %s (%s bytes, %s)]", fileIdOf[msgAt, subAt], fName, \
					(((msgAt, subAt) in fileSizeOf) ? fileSizeOf[msgAt, subAt] : "?"), (((msgAt, subAt) in fileTypeOf) ? fileTypeOf[msgAt, subAt] : "?"))
			}
		}

		if (msgAt in attachCountPerMsg) {
			for (subAt = 0; subAt < attachCountPerMsg[msgAt]; subAt++) {
				if (!((msgAt, subAt) in attachTextOf) && !((msgAt, subAt) in attachUrlOf)) continue
				qText = ((msgAt, subAt) in attachTextOf) ? attachTextOf[msgAt, subAt] : ""
				gsub(/[\]\n\r]/, " ", qText)
				if (length(qText) > 400) { qText = substr(qText, 1, 400) ; sub(/[\300-\377][\200-\277]*$/, "", qText) ; qText = qText "…" ; }
				qWhere = ""
				qUrl = ((msgAt, subAt) in attachUrlOf) ? attachUrlOf[msgAt, subAt] : ""
				if (match(qUrl, /\/archives\/[A-Z0-9]+\/p[0-9]+/)) {
					qWhere = substr(qUrl, RSTART + 10, RLENGTH - 10)
					qChan = qWhere ; sub(/\/.*/, "", qChan)
					qDigits = qWhere ; sub(/.*\/p/, "", qDigits)
					qWhere = "slack:" qChan ":" substr(qDigits, 1, 10) "." substr(qDigits, 11)
				}
				headAnnotations = headAnnotations sprintf(" [quoted: %s] %s", (qWhere != "" ? qWhere : "-"), qText)
			}
		}

		print sprintf("%s | %s |%s %s", tsOf[msgAt], (msgAt in userOf ? userOf[msgAt] : "?"), headAnnotations, ownStart(ownLines(dateFallbacks(((msgAt in trackingOf) && trackingOf[msgAt] != "tooling" && blockTextOf[msgAt] != "") ? blockTextOf[msgAt] : textOf[msgAt]))))
	}
}
