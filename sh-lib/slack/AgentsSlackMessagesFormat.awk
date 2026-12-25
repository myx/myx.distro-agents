#!/usr/bin/env awk
# Takes one single-line Slack conversations.history or conversations.replies JSON response on stdin, run under LC_ALL=C.
# Gives one "<ts> | <user> |<annotations> <text>" line per message, oldest first.
# The annotations are reactions, thread counts, files, quoted attachments, sender, tracking, session, subtype and runs. They stand ahead of the text, which may hold a newline.

BEGIN { msgCount = 0; apiOk = "true"; apiOkSeen = 0; jfLibrary = 1 ; jfLax = 1 ; }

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

## A text with no line reading as a message head `<ts> | <user> |`, and none starting as one of this formatter's annotations.
## Such a line is printed one space in, so a text can never pass for another's reply or sender.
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

## Tracks ts, user, bot_id, text, reactions, reply_count and latest_reply by message index, and prints in END as Slack does not fix the field order.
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

	## Everything below is nested under messages.<msgIndex>.: the prefix is taken off once.
	if (index(restPath, msgIndex ".") != 1) return
	afterIdx = substr(restPath, length(msgIndex) + 2)

	if (afterIdx == "subtype") { subtypeOf[msgIndex] = nodeValue; return; }
	if (afterIdx == "reply_count") { replyCountOf[msgIndex] = nodeValue; return; }
	if (afterIdx == "latest_reply") { latestReplyOf[msgIndex] = nodeValue; return; }
	## `chat.postMessage` metadata.event_payload.sender, present only when the sender asked for it.
	if (afterIdx == "metadata.event_payload.sender") { senderOf[msgIndex] = nodeValue; return; }
	## The run that wrote a tooling message and the run it was for: they let a run of a member dismiss another run of it, never itself.
	if (afterIdx == "metadata.event_payload.author_run") { authorRunOf[msgIndex] = nodeValue; return; }
	if (afterIdx == "metadata.event_payload.addressee_run") { addresseeRunOf[msgIndex] = nodeValue; return; }
	## A tracking post carries `event_payload.tracking`, said as `[tracking: <kind>]`: a reader tells input from it and never by the text.
	if (afterIdx == "metadata.event_payload.tracking") { trackingOf[msgIndex] = nodeValue; return; }
	## `event_payload.session` is the spawn id of the session the post belongs to.
	if (afterIdx == "metadata.event_payload.session") { sessionOf[msgIndex] = nodeValue; return; }
	## The text leaves of an event-track post's blocks, a block to a line, stand in for its text below. A `tooling` send keeps its own text whole.
	if (index(afterIdx, "blocks.") == 1 && afterIdx ~ /\.text$/) {
		subIndex = substr(afterIdx, length("blocks.") + 1)
		sub(/\..*/, "", subIndex)
		if (subIndex !~ /^[0-9]+$/) return
		if (msgIndex in blockTextOf) blockTextOf[msgIndex] = blockTextOf[msgIndex] ((blockLastOf[msgIndex] != subIndex) ? "\n" : " ")
		blockTextOf[msgIndex] = blockTextOf[msgIndex] nodeValue
		blockLastOf[msgIndex] = subIndex
		return
	}
	## A message's files[]: each is said on the head line as `[file: <id> <name> (<size> bytes, <type>)]`, and the id is what --slack-file-info takes.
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
	## A message's attachments[]: a shared message is said on the head line as `[quoted: slack:<channel>:<ts>] <text>`.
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

## Prints oldest-first, sorted on ts, as history returns newest-first and replies oldest-first. Annotations stay on the head line, never a line of their own.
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

		## Both runs of a tooling message are printed with the head annotations, beside the sender.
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
