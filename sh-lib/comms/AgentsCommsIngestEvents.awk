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
function storedPost(CommsIngestEventsLine,   fieldCount, CommsIngestEventsField, CommsIngestEventsFirst, CommsIngestEventsTag, CommsIngestEventsAt, CommsIngestEventsRest, CommsIngestEventsText) {
	fieldCount = split(CommsIngestEventsLine, CommsIngestEventsField, " | ")
	if (fieldCount < 3) return
	CommsIngestEventsFirst = CommsIngestEventsField[1]
	CommsIngestEventsText = ""
	for (CommsIngestEventsAt = 3 ; CommsIngestEventsAt <= fieldCount ; CommsIngestEventsAt++) CommsIngestEventsText = CommsIngestEventsText (CommsIngestEventsAt > 3 ? " | " : "") CommsIngestEventsField[CommsIngestEventsAt]
	if (index(CommsIngestEventsText, "[local: ") == 1) {
		CommsIngestEventsRest = substr(CommsIngestEventsText, 9) ; CommsIngestEventsAt = index(CommsIngestEventsRest, "]") ; if (CommsIngestEventsAt == 0) return
		CommsIngestEventsTag = substr(CommsIngestEventsRest, 1, CommsIngestEventsAt - 1)
		CommsIngestEventsText = substr(CommsIngestEventsRest, CommsIngestEventsAt + 2)
		if (CommsIngestEventsText != "") heldLocalText[CommsIngestEventsTag] = CommsIngestEventsEsc(CommsIngestEventsText)
		if (CommsIngestEventsFirst ~ /^[0-9]+\.[0-9]+$/) { heldMsg[CommsIngestEventsFirst] = 1 ; heldText[CommsIngestEventsFirst] = (CommsIngestEventsText != "" ? CommsIngestEventsEsc(CommsIngestEventsText) : heldLocalText[CommsIngestEventsTag]) ; heldLocalTs[CommsIngestEventsTag] = CommsIngestEventsFirst ; }
		return
	}
	if (CommsIngestEventsFirst ~ /^[0-9]+\.[0-9]+$/) { heldMsg[CommsIngestEventsFirst] = 1 ; heldText[CommsIngestEventsFirst] = CommsIngestEventsEsc(CommsIngestEventsText) ; }
}

## One stored event folded into what a new read is compared against: which messages are held, their text
## (from the body file where the line was cut), the live marks, the thread summary, the reply authors, the
## files and the unfurl targets.
function storedEvent(CommsIngestEventsLine, CommsIngestEventsDir,   CommsIngestEventsCol, colCount, CommsIngestEventsKind, CommsIngestEventsMid, CommsIngestEventsText) {
	colCount = split(CommsIngestEventsLine, CommsIngestEventsCol, "\t")
	if (colCount < 16) { storedPost(CommsIngestEventsLine) ; return ; }
	CommsIngestEventsKind = CommsIngestEventsCol[2] ; CommsIngestEventsMid = CommsIngestEventsCol[3]
	if (CommsIngestEventsKind == "msg" || CommsIngestEventsKind == "post") { heldMsg[CommsIngestEventsMid] = 1 ; heldText[CommsIngestEventsMid] = storedText(CommsIngestEventsCol[7], CommsIngestEventsDir, CommsIngestEventsCol[16]) ; return ; }
	if (CommsIngestEventsKind == "edit") { heldText[CommsIngestEventsMid] = storedText(CommsIngestEventsCol[7], CommsIngestEventsDir, CommsIngestEventsCol[16]) ; return ; }
	if (CommsIngestEventsKind == "rx") { heldMark[CommsIngestEventsMid, CommsIngestEventsCol[4], CommsIngestEventsCol[7]] = 1 ; return ; }
	if (CommsIngestEventsKind == "rx-") { delete heldMark[CommsIngestEventsMid, CommsIngestEventsCol[4], CommsIngestEventsCol[7]] ; return ; }
	if (CommsIngestEventsKind == "thr") { heldThr[CommsIngestEventsMid] = CommsIngestEventsCol[5] "\036" CommsIngestEventsCol[6] ; return ; }
	if (CommsIngestEventsKind == "thru") { heldThru[CommsIngestEventsMid, CommsIngestEventsCol[4]] = 1 ; return ; }
	if (CommsIngestEventsKind == "fl") { heldFl[CommsIngestEventsMid, CommsIngestEventsCol[5]] = 1 ; return ; }
	if (CommsIngestEventsKind == "att") { heldAtt[CommsIngestEventsMid, CommsIngestEventsCol[5]] = 1 ; return ; }
}

## A stored body as the line would have carried it: the escaped column, or the body file's own text escaped
## the same way, so the two sides of a comparison are one form.
function storedText(CommsIngestEventsColumn, CommsIngestEventsDir, bodyName,   CommsIngestEventsText, CommsIngestEventsOne) {
	if (bodyName == "") return CommsIngestEventsColumn
	CommsIngestEventsText = ""
	while ((getline CommsIngestEventsOne < (CommsIngestEventsDir "/" bodyName)) > 0) CommsIngestEventsText = (CommsIngestEventsText == "" ? CommsIngestEventsOne : CommsIngestEventsText "\n" CommsIngestEventsOne)
	close(CommsIngestEventsDir "/" bodyName)
	return CommsIngestEventsEsc(CommsIngestEventsText)
}

function CommsIngestEventsEsc(CommsIngestEventsValue) {
	gsub(/\r/, "", CommsIngestEventsValue)
	gsub(/\t/, "\\036", CommsIngestEventsValue)
	gsub(/\n/, "\\037", CommsIngestEventsValue)
	return CommsIngestEventsValue
}

## The message's own rendered body: a tooling post's text from its blocks where a tracking mark is
## present, as AgentsSlackMessagesFormat.awk decides it, and the `text` field otherwise.
function renderedBody(CommsIngestEventsIdx,   CommsIngestEventsText) {
	CommsIngestEventsText = ""
	if ((CommsIngestEventsIdx in trackingOf) && trackingOf[CommsIngestEventsIdx] != "tooling" && (CommsIngestEventsIdx in blockTextOf)) CommsIngestEventsText = blockTextOf[CommsIngestEventsIdx]
	if (CommsIngestEventsText == "") CommsIngestEventsText = ((CommsIngestEventsIdx in textOf) ? textOf[CommsIngestEventsIdx] : "")
	return CommsIngestEventsText
}

function jfNodeHook(CommsIngestEventsPath, nodeType, nodeValue, fromPos, toPos,   CommsIngestEventsIdx, CommsIngestEventsRest, CommsIngestEventsAfter, childIdx, CommsIngestEventsNum, CommsIngestEventsField) {
	if (CommsIngestEventsPath == "ok") { apiOk = nodeValue ; apiOkSeen = 1 ; return ; }
	if (CommsIngestEventsPath == "error") { apiError = nodeValue ; return ; }
	if (index(CommsIngestEventsPath, "messages.") != 1) return
	CommsIngestEventsRest = substr(CommsIngestEventsPath, length("messages.") + 1)
	CommsIngestEventsIdx = CommsIngestEventsRest
	sub(/\..*/, "", CommsIngestEventsIdx)
	if (CommsIngestEventsIdx !~ /^[0-9]+$/) return
	if (CommsIngestEventsIdx + 1 > msgCount) msgCount = CommsIngestEventsIdx + 1
	if (CommsIngestEventsRest == CommsIngestEventsIdx ".ts") { tsOf[CommsIngestEventsIdx] = nodeValue ; return ; }
	if (CommsIngestEventsRest == CommsIngestEventsIdx ".user") { userOf[CommsIngestEventsIdx] = nodeValue ; return ; }
	if (CommsIngestEventsRest == CommsIngestEventsIdx ".bot_id") { botOf[CommsIngestEventsIdx] = nodeValue ; return ; }
	if (CommsIngestEventsRest == CommsIngestEventsIdx ".subtype") { subOf[CommsIngestEventsIdx] = nodeValue ; return ; }
	if (CommsIngestEventsRest == CommsIngestEventsIdx ".thread_ts") { threadTsOf[CommsIngestEventsIdx] = nodeValue ; return ; }
	if (CommsIngestEventsRest == CommsIngestEventsIdx ".text") { textOf[CommsIngestEventsIdx] = nodeValue ; return ; }
	if (CommsIngestEventsRest == CommsIngestEventsIdx ".reply_count") { replyCountOf[CommsIngestEventsIdx] = nodeValue ; return ; }
	if (CommsIngestEventsRest == CommsIngestEventsIdx ".latest_reply") { latestReplyOf[CommsIngestEventsIdx] = nodeValue ; return ; }
	if (index(CommsIngestEventsRest, CommsIngestEventsIdx ".") != 1) return
	CommsIngestEventsAfter = substr(CommsIngestEventsRest, length(CommsIngestEventsIdx) + 2)
	if (CommsIngestEventsAfter == "edited.user") { editedByOf[CommsIngestEventsIdx] = nodeValue ; return ; }
	if (CommsIngestEventsAfter == "metadata.event_payload.sender") { senderOf[CommsIngestEventsIdx] = nodeValue ; return ; }
	if (CommsIngestEventsAfter == "metadata.event_payload.author_run") { authorRunOf[CommsIngestEventsIdx] = nodeValue ; return ; }
	if (CommsIngestEventsAfter == "metadata.event_payload.addressee_run") { addresseeRunOf[CommsIngestEventsIdx] = nodeValue ; return ; }
	if (CommsIngestEventsAfter == "metadata.event_payload.tracking") { trackingOf[CommsIngestEventsIdx] = nodeValue ; return ; }
	if (CommsIngestEventsAfter == "metadata.event_payload.session") { sessionOf[CommsIngestEventsIdx] = nodeValue ; return ; }
	if (index(CommsIngestEventsAfter, "blocks.") == 1 && CommsIngestEventsAfter ~ /\.text$/) {
		childIdx = substr(CommsIngestEventsAfter, length("blocks.") + 1) ; sub(/\..*/, "", childIdx)
		if (childIdx !~ /^[0-9]+$/) return
		blockTextOf[CommsIngestEventsIdx] = blockTextOf[CommsIngestEventsIdx] ((CommsIngestEventsIdx in blockLastOf && blockLastOf[CommsIngestEventsIdx] != childIdx) ? "\n" : "") nodeValue
		blockLastOf[CommsIngestEventsIdx] = childIdx
		return
	}
	if (index(CommsIngestEventsAfter, "reply_users.") == 1) { replyUsersOf[CommsIngestEventsIdx] = replyUsersOf[CommsIngestEventsIdx] " " nodeValue ; return ; }
	if (index(CommsIngestEventsAfter, "reactions.") == 1) {
		CommsIngestEventsRest = substr(CommsIngestEventsAfter, length("reactions.") + 1) ; childIdx = CommsIngestEventsRest ; sub(/\..*/, "", childIdx)
		if (childIdx !~ /^[0-9]+$/) return
		CommsIngestEventsNum = extCount("reaction", CommsIngestEventsIdx) ; if (childIdx + 1 > CommsIngestEventsNum) extSet("reaction", CommsIngestEventsIdx, childIdx + 1)
		CommsIngestEventsField = substr(CommsIngestEventsRest, length(childIdx) + 2)
		if (CommsIngestEventsField == "name") reactionNameOf[CommsIngestEventsIdx, childIdx] = nodeValue
		else if (CommsIngestEventsField == "count") reactionCountOf[CommsIngestEventsIdx, childIdx] = nodeValue
		else if (index(CommsIngestEventsField, "users.") == 1) reactionUsersOf[CommsIngestEventsIdx, childIdx] = reactionUsersOf[CommsIngestEventsIdx, childIdx] (reactionUsersOf[CommsIngestEventsIdx, childIdx] == "" ? "" : " ") nodeValue
		return
	}
	if (index(CommsIngestEventsAfter, "files.") == 1) {
		CommsIngestEventsRest = substr(CommsIngestEventsAfter, length("files.") + 1) ; childIdx = CommsIngestEventsRest ; sub(/\..*/, "", childIdx)
		if (childIdx !~ /^[0-9]+$/) return
		CommsIngestEventsNum = extCount("file", CommsIngestEventsIdx) ; if (childIdx + 1 > CommsIngestEventsNum) extSet("file", CommsIngestEventsIdx, childIdx + 1)
		CommsIngestEventsField = substr(CommsIngestEventsRest, length(childIdx) + 2)
		if (CommsIngestEventsField == "id") fileIdOf[CommsIngestEventsIdx, childIdx] = nodeValue
		else if (CommsIngestEventsField == "name") fileNameOf[CommsIngestEventsIdx, childIdx] = nodeValue
		else if (CommsIngestEventsField == "size") fileSizeOf[CommsIngestEventsIdx, childIdx] = nodeValue
		else if (CommsIngestEventsField == "mimetype") fileTypeOf[CommsIngestEventsIdx, childIdx] = nodeValue
		return
	}
	if (index(CommsIngestEventsAfter, "attachments.") == 1) {
		CommsIngestEventsRest = substr(CommsIngestEventsAfter, length("attachments.") + 1) ; childIdx = CommsIngestEventsRest ; sub(/\..*/, "", childIdx)
		if (childIdx !~ /^[0-9]+$/) return
		CommsIngestEventsNum = extCount("attach", CommsIngestEventsIdx) ; if (childIdx + 1 > CommsIngestEventsNum) extSet("attach", CommsIngestEventsIdx, childIdx + 1)
		CommsIngestEventsField = substr(CommsIngestEventsRest, length(childIdx) + 2)
		if (CommsIngestEventsField == "text") attachTextOf[CommsIngestEventsIdx, childIdx] = nodeValue
		else if (CommsIngestEventsField == "from_url" || CommsIngestEventsField == "original_url") attachUrlOf[CommsIngestEventsIdx, childIdx] = nodeValue
		return
	}
}

## How many children of one nested array a message carries: awk 3 has no per-key count of its own, and a
## parallel name per array is one more thing to get wrong.
function extCount(CommsIngestEventsKind, CommsIngestEventsIdx) { return (extCountOf[CommsIngestEventsKind, CommsIngestEventsIdx] == "" ? 0 : extCountOf[CommsIngestEventsKind, CommsIngestEventsIdx]) ; }
function extSet(CommsIngestEventsKind, CommsIngestEventsIdx, CommsIngestEventsValue) { extCountOf[CommsIngestEventsKind, CommsIngestEventsIdx] = CommsIngestEventsValue ; }

## The message id an unfurl points at, from Slack's own `/p<digits>` form (`…/p1793394716507419`).
function unfurlTarget(CommsIngestEventsUrl,   CommsIngestEventsDigits) {
	if (!match(CommsIngestEventsUrl, /\/p[0-9]+/)) return ""
	CommsIngestEventsDigits = substr(CommsIngestEventsUrl, RSTART + 2, RLENGTH - 2)
	CommsIngestEventsDigits = substr(CommsIngestEventsDigits, 1, 10) "." substr(CommsIngestEventsDigits, 11)
	return CommsIngestEventsDigits
}

{ jfConsumeText($0) ; }

END {
	if (apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: Slack API call failed: ok:false%s\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 1
	}
	for (msgIdx = 0 ; msgIdx < msgCount ; msgIdx++) {
		if (!(msgIdx in tsOf) || tsOf[msgIdx] == "") continue
		CommsIngestEventsMid = tsOf[msgIdx]
		CommsIngestEventsAuthor = (msgIdx in userOf) ? userOf[msgIdx] : ((msgIdx in botOf) ? botOf[msgIdx] : "")
		botId = (msgIdx in botOf) ? botOf[msgIdx] : ""
		CommsIngestEventsPar = (msgIdx in threadTsOf) ? threadTsOf[msgIdx] : ""
		CommsIngestEventsText = renderedBody(msgIdx)
		if (!(CommsIngestEventsMid in heldMsg)) {
			CommsIngestEventsEmit("msg", CommsIngestEventsMid, CommsIngestEventsAuthor, CommsIngestEventsMid, "", CommsIngestEventsEsc(CommsIngestEventsText), botId, ((msgIdx in subOf) ? subOf[msgIdx] : ""), CommsIngestEventsPar, ((msgIdx in senderOf) ? senderOf[msgIdx] : ""), ((msgIdx in trackingOf) ? trackingOf[msgIdx] : ""), ((msgIdx in sessionOf) ? sessionOf[msgIdx] : ""), ((msgIdx in authorRunOf) ? authorRunOf[msgIdx] : ""), ((msgIdx in addresseeRunOf) ? addresseeRunOf[msgIdx] : ""), "")
		} else if (CommsIngestEventsEsc(CommsIngestEventsText) != heldText[CommsIngestEventsMid]) {
			CommsIngestEventsEmit("edit", CommsIngestEventsMid, ((msgIdx in editedByOf) ? editedByOf[msgIdx] : CommsIngestEventsAuthor), "", "", CommsIngestEventsEsc(CommsIngestEventsText), "", "", "", "", "", "", "", "", "")
		}
		for (childIdx = 0 ; childIdx < extCount("reaction", msgIdx) ; childIdx++) {
			CommsIngestEventsName = ((msgIdx, childIdx) in reactionNameOf) ? reactionNameOf[msgIdx, childIdx] : ""
			if (CommsIngestEventsName == "") continue
			userCount = split(((msgIdx, childIdx) in reactionUsersOf) ? reactionUsersOf[msgIdx, childIdx] : "", userList, " ")
			for (userIdx = 1 ; userIdx <= userCount ; userIdx++) if (!((CommsIngestEventsMid, userList[userIdx], CommsIngestEventsName) in heldMark)) CommsIngestEventsEmit("rx", CommsIngestEventsMid, userList[userIdx], "", "", CommsIngestEventsName, "", "", "", "", "", "", "", "", "")
		}
		for (markKey in heldMark) {
			split(markKey, markKeyParts, SUBSEP)
			if (markKeyParts[1] != CommsIngestEventsMid) continue
			if (!reactedNow(msgIdx, markKeyParts[2], markKeyParts[3])) CommsIngestEventsEmit("rx-", CommsIngestEventsMid, markKeyParts[2], "", "", markKeyParts[3], "", "", "", "", "", "", "", "", "")
		}
		threadNow = ((msgIdx in replyCountOf) ? replyCountOf[msgIdx] : "") "\036" ((msgIdx in latestReplyOf) ? latestReplyOf[msgIdx] : "")
		if (threadNow != "\036" && threadNow != ((CommsIngestEventsMid in heldThr) ? heldThr[CommsIngestEventsMid] : "")) CommsIngestEventsEmit("thr", CommsIngestEventsMid, "", ((msgIdx in replyCountOf) ? replyCountOf[msgIdx] : ""), ((msgIdx in latestReplyOf) ? latestReplyOf[msgIdx] : ""), "", "", "", "", "", "", "", "", "", "")
		userCount = split(((msgIdx in replyUsersOf) ? replyUsersOf[msgIdx] : ""), userList, " ")
		for (userIdx = 1 ; userIdx <= userCount ; userIdx++) if (userList[userIdx] != "" && !((CommsIngestEventsMid, userList[userIdx]) in heldThru)) CommsIngestEventsEmit("thru", CommsIngestEventsMid, userList[userIdx], "", "", "", "", "", "", "", "", "", "", "", "")
		for (childIdx = 0 ; childIdx < extCount("file", msgIdx) ; childIdx++) {
			fileId = ((msgIdx, childIdx) in fileIdOf) ? fileIdOf[msgIdx, childIdx] : ""
			if (fileId == "" || ((CommsIngestEventsMid, fileId) in heldFl)) continue
			CommsIngestEventsEmit("fl", CommsIngestEventsMid, "", fileId, (((msgIdx, childIdx) in fileSizeOf) ? fileSizeOf[msgIdx, childIdx] : "") " " (((msgIdx, childIdx) in fileTypeOf) ? fileTypeOf[msgIdx, childIdx] : ""), ((msgIdx, childIdx) in fileNameOf) ? fileNameOf[msgIdx, childIdx] : "", "", "", "", "", "", "", "", "", "")
		}
		for (childIdx = 0 ; childIdx < extCount("attach", msgIdx) ; childIdx++) {
			CommsIngestEventsTarget = unfurlTarget(((msgIdx, childIdx) in attachUrlOf) ? attachUrlOf[msgIdx, childIdx] : "")
			if (((CommsIngestEventsMid, CommsIngestEventsTarget) in heldAtt)) continue
			CommsIngestEventsEmit("att", CommsIngestEventsMid, "", CommsIngestEventsTarget, "", CommsIngestEventsEsc(((msgIdx, childIdx) in attachTextOf) ? attachTextOf[msgIdx, childIdx] : ""), "", "", "", "", "", "", "", "", "")
		}
	}
}

## Whether the read still carries a mark the store holds: asked of the walk's own collected users.
function reactedNow(CommsIngestEventsIdx, CommsIngestEventsUser, CommsIngestEventsName,   childIdx, userCount, userList, userIdx) {
	for (childIdx = 0 ; childIdx < extCount("reaction", CommsIngestEventsIdx) ; childIdx++) {
		if (((CommsIngestEventsIdx, childIdx) in reactionNameOf) && reactionNameOf[CommsIngestEventsIdx, childIdx] == CommsIngestEventsName) {
			userCount = split(((CommsIngestEventsIdx, childIdx) in reactionUsersOf) ? reactionUsersOf[CommsIngestEventsIdx, childIdx] : "", userList, " ")
			for (userIdx = 1 ; userIdx <= userCount ; userIdx++) if (userList[userIdx] == CommsIngestEventsUser) return 1
		}
	}
	return 0
}

function CommsIngestEventsEmit(CommsIngestEventsKind, CommsIngestEventsMid, userId, CommsIngestEventsValueOne, CommsIngestEventsValueTwo, CommsIngestEventsExtra, CommsIngestEventsBot, CommsIngestEventsSubtype, CommsIngestEventsPar, CommsIngestEventsSender, CommsIngestEventsTrack, CommsIngestEventsSess, CommsIngestEventsArun, CommsIngestEventsAdrun, CommsIngestEventsBody) {
	printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", CommsIngestEventsEsc(CommsIngestEventsKind), CommsIngestEventsEsc(CommsIngestEventsMid), CommsIngestEventsEsc(userId), CommsIngestEventsEsc(CommsIngestEventsValueOne), CommsIngestEventsEsc(CommsIngestEventsValueTwo), CommsIngestEventsExtra, CommsIngestEventsEsc(CommsIngestEventsBot), CommsIngestEventsEsc(CommsIngestEventsSubtype), CommsIngestEventsEsc(CommsIngestEventsPar), CommsIngestEventsEsc(CommsIngestEventsSender), CommsIngestEventsEsc(CommsIngestEventsTrack), CommsIngestEventsEsc(CommsIngestEventsSess), CommsIngestEventsEsc(CommsIngestEventsArun), CommsIngestEventsEsc(CommsIngestEventsAdrun), CommsIngestEventsEsc(CommsIngestEventsBody)
}
