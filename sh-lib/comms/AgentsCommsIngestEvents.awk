#!/usr/bin/env awk
## The comms cache's events from one Slack read: stdin one raw conversations.history or
## conversations.replies body, stdout the fifteen columns of an event row without its `id`, one a line,
## compared against what the source's event files already hold (-v storeFiles, space-separated). A kind is
## emitted only where the store does not already hold it, and a mark the store holds and the read lacks is an
## `rx-`, which is the one removal a comparison can see. Order and duplicates are the caller's:
## the rows are sorted and deduplicated before any id is pasted on. LC_ALL=C.
## The column meanings, the two escapes and the threshold live in myx.distro-agents/MAGIC.md (§ comms events).
BEGIN {
	jfLibrary = 1 ; jfLax = 1
	msgCount = 0 ; apiOk = "true" ; apiOkSeen = 0
	headBytes = (headBytes == "" ? 400 : headBytes + 0)
	lineBytes = (lineBytes == "" ? 2000 : lineBytes + 0)
	storeCount = split(storeFiles, storeList, " ")
	for (storeIndex = 1 ; storeIndex <= storeCount ; storeIndex++) {
		if (storeList[storeIndex] == "") continue
		storeDir = storeList[storeIndex] ; sub(/\/[^\/]*$/, "", storeDir)
		while ((getline storeLine < storeList[storeIndex]) > 0) storedEvent(storeLine, storeDir)
		close(storeList[storeIndex])
	}
}

## A line of the store of our own posts (`<first field> | <poster> | [local: <id>] <text>`), folded as the message it
## says is held. One message is stored once, so a read that carries it again makes no second `msg` of it, and no `edit` of a text the
## store already holds. The tag is the join between the post's own line, at its own time, and the line that records its Slack ts.
function storedPost(eventLine,   fieldCount, eventField, eventFirst, eventTag, eventAt, eventRest, eventText) {
	fieldCount = split(eventLine, eventField, " | ")
	if (fieldCount < 3) return
	eventFirst = eventField[1]
	eventText = ""
	for (eventAt = 3 ; eventAt <= fieldCount ; eventAt++) eventText = eventText (eventAt > 3 ? " | " : "") eventField[eventAt]
	if (index(eventText, "[local: ") == 1) {
		eventRest = substr(eventText, 9) ; eventAt = index(eventRest, "]") ; if (eventAt == 0) return
		eventTag = substr(eventRest, 1, eventAt - 1)
		eventText = substr(eventRest, eventAt + 2)
		if (eventText != "") heldLocalText[eventTag] = eventEsc(eventText)
		if (eventFirst ~ /^[0-9]+\.[0-9]+$/) { heldMsg[eventFirst] = 1 ; heldText[eventFirst] = (eventText != "" ? eventEsc(eventText) : heldLocalText[eventTag]) ; heldLocalTs[eventTag] = eventFirst ; }
		return
	}
	if (eventFirst ~ /^[0-9]+\.[0-9]+$/) { heldMsg[eventFirst] = 1 ; heldText[eventFirst] = eventEsc(eventText) ; }
}

## One stored event folded into what a new read is compared against: which messages are held, their text
## (from the body file where the line was cut), the live marks, the thread summary, the reply authors, the
## files and the unfurl targets.
function storedEvent(eventLine, eventDir,   eventCol, colCount, eventKind, eventMid, eventText) {
	colCount = split(eventLine, eventCol, "\t")
	if (colCount < 16) { storedPost(eventLine) ; return ; }
	eventKind = eventCol[2] ; eventMid = eventCol[3]
	if (eventKind == "msg" || eventKind == "post") { heldMsg[eventMid] = 1 ; heldText[eventMid] = storedText(eventCol[7], eventDir, eventCol[16]) ; return ; }
	if (eventKind == "edit") { heldText[eventMid] = storedText(eventCol[7], eventDir, eventCol[16]) ; return ; }
	if (eventKind == "rx") { heldMark[eventMid, eventCol[4], eventCol[7]] = 1 ; return ; }
	if (eventKind == "rx-") { delete heldMark[eventMid, eventCol[4], eventCol[7]] ; return ; }
	if (eventKind == "thr") { heldThr[eventMid] = eventCol[5] "\036" eventCol[6] ; return ; }
	if (eventKind == "thru") { heldThru[eventMid, eventCol[4]] = 1 ; return ; }
	if (eventKind == "fl") { heldFl[eventMid, eventCol[5]] = 1 ; return ; }
	if (eventKind == "att") { heldAtt[eventMid, eventCol[5]] = 1 ; return ; }
}

## A stored body as the line would have carried it: the escaped column, or the body file's own text escaped
## the same way, so the two sides of a comparison are one form.
function storedText(eventColumn, eventDir, bodyName,   eventText, eventOne) {
	if (bodyName == "") return eventColumn
	eventText = ""
	while ((getline eventOne < (eventDir "/" bodyName)) > 0) eventText = (eventText == "" ? eventOne : eventText "\n" eventOne)
	close(eventDir "/" bodyName)
	return eventEsc(eventText)
}

function eventEsc(eventValue) {
	gsub(/\r/, "", eventValue)
	gsub(/\t/, "\\036", eventValue)
	gsub(/\n/, "\\037", eventValue)
	return eventValue
}

## The message's own rendered body: a tooling post's text from its blocks where a tracking mark is
## present, as AgentsSlackMessagesFormat.awk decides it, and the `text` field otherwise.
function renderedBody(eventIdx,   eventText) {
	eventText = ""
	if ((eventIdx in trackingOf) && trackingOf[eventIdx] != "tooling" && (eventIdx in blockTextOf)) eventText = blockTextOf[eventIdx]
	if (eventText == "") eventText = ((eventIdx in textOf) ? textOf[eventIdx] : "")
	return eventText
}

function jfNodeHook(eventPath, nodeType, nodeValue, fromPos, toPos,   eventIdx, eventRest, eventAfter, childIdx, eventNum, eventField) {
	if (eventPath == "ok") { apiOk = nodeValue ; apiOkSeen = 1 ; return ; }
	if (eventPath == "error") { apiError = nodeValue ; return ; }
	if (index(eventPath, "messages.") != 1) return
	eventRest = substr(eventPath, length("messages.") + 1)
	eventIdx = eventRest
	sub(/\..*/, "", eventIdx)
	if (eventIdx !~ /^[0-9]+$/) return
	if (eventIdx + 1 > msgCount) msgCount = eventIdx + 1
	if (eventRest == eventIdx ".ts") { tsOf[eventIdx] = nodeValue ; return ; }
	if (eventRest == eventIdx ".user") { userOf[eventIdx] = nodeValue ; return ; }
	if (eventRest == eventIdx ".bot_id") { botOf[eventIdx] = nodeValue ; return ; }
	if (eventRest == eventIdx ".subtype") { subOf[eventIdx] = nodeValue ; return ; }
	if (eventRest == eventIdx ".thread_ts") { threadTsOf[eventIdx] = nodeValue ; return ; }
	if (eventRest == eventIdx ".text") { textOf[eventIdx] = nodeValue ; return ; }
	if (eventRest == eventIdx ".reply_count") { replyCountOf[eventIdx] = nodeValue ; return ; }
	if (eventRest == eventIdx ".latest_reply") { latestReplyOf[eventIdx] = nodeValue ; return ; }
	if (index(eventRest, eventIdx ".") != 1) return
	eventAfter = substr(eventRest, length(eventIdx) + 2)
	if (eventAfter == "edited.user") { editedByOf[eventIdx] = nodeValue ; return ; }
	if (eventAfter == "metadata.event_payload.sender") { senderOf[eventIdx] = nodeValue ; return ; }
	if (eventAfter == "metadata.event_payload.author_run") { authorRunOf[eventIdx] = nodeValue ; return ; }
	if (eventAfter == "metadata.event_payload.addressee_run") { addresseeRunOf[eventIdx] = nodeValue ; return ; }
	if (eventAfter == "metadata.event_payload.tracking") { trackingOf[eventIdx] = nodeValue ; return ; }
	if (eventAfter == "metadata.event_payload.session") { sessionOf[eventIdx] = nodeValue ; return ; }
	if (index(eventAfter, "blocks.") == 1 && eventAfter ~ /\.text$/) {
		childIdx = substr(eventAfter, length("blocks.") + 1) ; sub(/\..*/, "", childIdx)
		if (childIdx !~ /^[0-9]+$/) return
		blockTextOf[eventIdx] = blockTextOf[eventIdx] ((eventIdx in blockLastOf && blockLastOf[eventIdx] != childIdx) ? "\n" : "") nodeValue
		blockLastOf[eventIdx] = childIdx
		return
	}
	if (index(eventAfter, "reply_users.") == 1) { replyUsersOf[eventIdx] = replyUsersOf[eventIdx] " " nodeValue ; return ; }
	if (index(eventAfter, "reactions.") == 1) {
		eventRest = substr(eventAfter, length("reactions.") + 1) ; childIdx = eventRest ; sub(/\..*/, "", childIdx)
		if (childIdx !~ /^[0-9]+$/) return
		eventNum = extCount("reaction", eventIdx) ; if (childIdx + 1 > eventNum) extSet("reaction", eventIdx, childIdx + 1)
		eventField = substr(eventRest, length(childIdx) + 2)
		if (eventField == "name") reactionNameOf[eventIdx, childIdx] = nodeValue
		else if (eventField == "count") reactionCountOf[eventIdx, childIdx] = nodeValue
		else if (index(eventField, "users.") == 1) reactionUsersOf[eventIdx, childIdx] = reactionUsersOf[eventIdx, childIdx] (reactionUsersOf[eventIdx, childIdx] == "" ? "" : " ") nodeValue
		return
	}
	if (index(eventAfter, "files.") == 1) {
		eventRest = substr(eventAfter, length("files.") + 1) ; childIdx = eventRest ; sub(/\..*/, "", childIdx)
		if (childIdx !~ /^[0-9]+$/) return
		eventNum = extCount("file", eventIdx) ; if (childIdx + 1 > eventNum) extSet("file", eventIdx, childIdx + 1)
		eventField = substr(eventRest, length(childIdx) + 2)
		if (eventField == "id") fileIdOf[eventIdx, childIdx] = nodeValue
		else if (eventField == "name") fileNameOf[eventIdx, childIdx] = nodeValue
		else if (eventField == "size") fileSizeOf[eventIdx, childIdx] = nodeValue
		else if (eventField == "mimetype") fileTypeOf[eventIdx, childIdx] = nodeValue
		return
	}
	if (index(eventAfter, "attachments.") == 1) {
		eventRest = substr(eventAfter, length("attachments.") + 1) ; childIdx = eventRest ; sub(/\..*/, "", childIdx)
		if (childIdx !~ /^[0-9]+$/) return
		eventNum = extCount("attach", eventIdx) ; if (childIdx + 1 > eventNum) extSet("attach", eventIdx, childIdx + 1)
		eventField = substr(eventRest, length(childIdx) + 2)
		if (eventField == "text") attachTextOf[eventIdx, childIdx] = nodeValue
		else if (eventField == "from_url" || eventField == "original_url") attachUrlOf[eventIdx, childIdx] = nodeValue
		return
	}
}

## How many children of one nested array a message carries: awk 3 has no per-key count of its own, and a
## parallel name per array is one more thing to get wrong.
function extCount(eventKind, eventIdx) { return (extCountOf[eventKind, eventIdx] == "" ? 0 : extCountOf[eventKind, eventIdx]) ; }
function extSet(eventKind, eventIdx, eventValue) { extCountOf[eventKind, eventIdx] = eventValue ; }

## The message id an unfurl points at, from Slack's own `/p<digits>` form (`…/p1793394716507419`).
function unfurlTarget(eventUrl,   eventDigits) {
	if (!match(eventUrl, /\/p[0-9]+/)) return ""
	eventDigits = substr(eventUrl, RSTART + 2, RLENGTH - 2)
	eventDigits = substr(eventDigits, 1, 10) "." substr(eventDigits, 11)
	return eventDigits
}

{ jfConsumeText($0) ; }

END {
	if (apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: Slack API call failed: ok:false%s\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 1
	}
	for (msgIdx = 0 ; msgIdx < msgCount ; msgIdx++) {
		if (!(msgIdx in tsOf) || tsOf[msgIdx] == "") continue
		eventMid = tsOf[msgIdx]
		eventAuthor = (msgIdx in userOf) ? userOf[msgIdx] : ((msgIdx in botOf) ? botOf[msgIdx] : "")
		botId = (msgIdx in botOf) ? botOf[msgIdx] : ""
		eventPar = (msgIdx in threadTsOf) ? threadTsOf[msgIdx] : ""
		eventText = renderedBody(msgIdx)
		if (!(eventMid in heldMsg)) {
			eventEmit("msg", eventMid, eventAuthor, eventMid, "", eventEsc(eventText), botId, ((msgIdx in subOf) ? subOf[msgIdx] : ""), eventPar, ((msgIdx in senderOf) ? senderOf[msgIdx] : ""), ((msgIdx in trackingOf) ? trackingOf[msgIdx] : ""), ((msgIdx in sessionOf) ? sessionOf[msgIdx] : ""), ((msgIdx in authorRunOf) ? authorRunOf[msgIdx] : ""), ((msgIdx in addresseeRunOf) ? addresseeRunOf[msgIdx] : ""), "")
		} else if (eventEsc(eventText) != heldText[eventMid]) {
			eventEmit("edit", eventMid, ((msgIdx in editedByOf) ? editedByOf[msgIdx] : eventAuthor), "", "", eventEsc(eventText), "", "", "", "", "", "", "", "", "")
		}
		for (childIdx = 0 ; childIdx < extCount("reaction", msgIdx) ; childIdx++) {
			eventName = ((msgIdx, childIdx) in reactionNameOf) ? reactionNameOf[msgIdx, childIdx] : ""
			if (eventName == "") continue
			userCount = split(((msgIdx, childIdx) in reactionUsersOf) ? reactionUsersOf[msgIdx, childIdx] : "", userList, " ")
			for (userIdx = 1 ; userIdx <= userCount ; userIdx++) if (!((eventMid, userList[userIdx], eventName) in heldMark)) eventEmit("rx", eventMid, userList[userIdx], "", "", eventName, "", "", "", "", "", "", "", "", "")
		}
		for (markKey in heldMark) {
			split(markKey, markKeyParts, SUBSEP)
			if (markKeyParts[1] != eventMid) continue
			if (!reactedNow(msgIdx, markKeyParts[2], markKeyParts[3])) eventEmit("rx-", eventMid, markKeyParts[2], "", "", markKeyParts[3], "", "", "", "", "", "", "", "", "")
		}
		threadNow = ((msgIdx in replyCountOf) ? replyCountOf[msgIdx] : "") "\036" ((msgIdx in latestReplyOf) ? latestReplyOf[msgIdx] : "")
		if (threadNow != "\036" && threadNow != ((eventMid in heldThr) ? heldThr[eventMid] : "")) eventEmit("thr", eventMid, "", ((msgIdx in replyCountOf) ? replyCountOf[msgIdx] : ""), ((msgIdx in latestReplyOf) ? latestReplyOf[msgIdx] : ""), "", "", "", "", "", "", "", "", "", "")
		userCount = split(((msgIdx in replyUsersOf) ? replyUsersOf[msgIdx] : ""), userList, " ")
		for (userIdx = 1 ; userIdx <= userCount ; userIdx++) if (userList[userIdx] != "" && !((eventMid, userList[userIdx]) in heldThru)) eventEmit("thru", eventMid, userList[userIdx], "", "", "", "", "", "", "", "", "", "", "", "")
		for (childIdx = 0 ; childIdx < extCount("file", msgIdx) ; childIdx++) {
			fileId = ((msgIdx, childIdx) in fileIdOf) ? fileIdOf[msgIdx, childIdx] : ""
			if (fileId == "" || ((eventMid, fileId) in heldFl)) continue
			eventEmit("fl", eventMid, "", fileId, (((msgIdx, childIdx) in fileSizeOf) ? fileSizeOf[msgIdx, childIdx] : "") " " (((msgIdx, childIdx) in fileTypeOf) ? fileTypeOf[msgIdx, childIdx] : ""), ((msgIdx, childIdx) in fileNameOf) ? fileNameOf[msgIdx, childIdx] : "", "", "", "", "", "", "", "", "", "")
		}
		for (childIdx = 0 ; childIdx < extCount("attach", msgIdx) ; childIdx++) {
			eventTarget = unfurlTarget(((msgIdx, childIdx) in attachUrlOf) ? attachUrlOf[msgIdx, childIdx] : "")
			if (((eventMid, eventTarget) in heldAtt)) continue
			eventEmit("att", eventMid, "", eventTarget, "", eventEsc(((msgIdx, childIdx) in attachTextOf) ? attachTextOf[msgIdx, childIdx] : ""), "", "", "", "", "", "", "", "", "")
		}
	}
}

## Whether the read still carries a mark the store holds: asked of the walk's own collected users.
function reactedNow(eventIdx, eventUser, eventName,   childIdx, userCount, userList, userIdx) {
	for (childIdx = 0 ; childIdx < extCount("reaction", eventIdx) ; childIdx++) {
		if (((eventIdx, childIdx) in reactionNameOf) && reactionNameOf[eventIdx, childIdx] == eventName) {
			userCount = split(((eventIdx, childIdx) in reactionUsersOf) ? reactionUsersOf[eventIdx, childIdx] : "", userList, " ")
			for (userIdx = 1 ; userIdx <= userCount ; userIdx++) if (userList[userIdx] == eventUser) return 1
		}
	}
	return 0
}

function eventEmit(eventKind, eventMid, userId, eventValueOne, eventValueTwo, eventExtra, eventBot, eventSubtype, eventPar, eventSender, eventTrack, eventSess, eventArun, eventAdrun, eventBody) {
	printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", eventEsc(eventKind), eventEsc(eventMid), eventEsc(userId), eventEsc(eventValueOne), eventEsc(eventValueTwo), eventExtra, eventEsc(eventBot), eventEsc(eventSubtype), eventEsc(eventPar), eventEsc(eventSender), eventEsc(eventTrack), eventEsc(eventSess), eventEsc(eventArun), eventEsc(eventAdrun), eventEsc(eventBody)
}
