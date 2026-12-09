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
function storedPost(line,   fieldCount, field, first, tag, at, rest, text) {
	fieldCount = split(line, field, " | ")
	if (fieldCount < 3) return
	first = field[1]
	text = ""
	for (at = 3 ; at <= fieldCount ; at++) text = text (at > 3 ? " | " : "") field[at]
	if (index(text, "[local: ") == 1) {
		rest = substr(text, 9) ; at = index(rest, "]") ; if (at == 0) return
		tag = substr(rest, 1, at - 1)
		text = substr(rest, at + 2)
		if (text != "") heldLocalText[tag] = esc(text)
		if (first ~ /^[0-9]+\.[0-9]+$/) { heldMsg[first] = 1 ; heldText[first] = (text != "" ? esc(text) : heldLocalText[tag]) ; heldLocalTs[tag] = first ; }
		return
	}
	if (first ~ /^[0-9]+\.[0-9]+$/) { heldMsg[first] = 1 ; heldText[first] = esc(text) ; }
}

## One stored event folded into what a new read is compared against: which messages are held, their text
## (from the body file where the line was cut), the live marks, the thread summary, the reply authors, the
## files and the unfurl targets.
function storedEvent(line, dir,   col, colCount, kind, mid, text) {
	colCount = split(line, col, "\t")
	if (colCount < 16) { storedPost(line) ; return ; }
	kind = col[2] ; mid = col[3]
	if (kind == "msg" || kind == "post") { heldMsg[mid] = 1 ; heldText[mid] = storedText(col[7], dir, col[16]) ; return ; }
	if (kind == "edit") { heldText[mid] = storedText(col[7], dir, col[16]) ; return ; }
	if (kind == "rx") { heldMark[mid, col[4], col[7]] = 1 ; return ; }
	if (kind == "rx-") { delete heldMark[mid, col[4], col[7]] ; return ; }
	if (kind == "thr") { heldThr[mid] = col[5] "\036" col[6] ; return ; }
	if (kind == "thru") { heldThru[mid, col[4]] = 1 ; return ; }
	if (kind == "fl") { heldFl[mid, col[5]] = 1 ; return ; }
	if (kind == "att") { heldAtt[mid, col[5]] = 1 ; return ; }
}

## A stored body as the line would have carried it: the escaped column, or the body file's own text escaped
## the same way, so the two sides of a comparison are one form.
function storedText(column, dir, bodyName,   text, one) {
	if (bodyName == "") return column
	text = ""
	while ((getline one < (dir "/" bodyName)) > 0) text = (text == "" ? one : text "\n" one)
	close(dir "/" bodyName)
	return esc(text)
}

function esc(value) {
	gsub(/\r/, "", value)
	gsub(/\t/, "\\036", value)
	gsub(/\n/, "\\037", value)
	return value
}

## The message's own rendered body: a tooling post's text from its blocks where a tracking mark is
## present, as AgentsSlackMessagesFormat.awk decides it, and the `text` field otherwise.
function renderedBody(idx,   text) {
	text = ""
	if ((idx in trackingOf) && trackingOf[idx] != "tooling" && (idx in blockTextOf)) text = blockTextOf[idx]
	if (text == "") text = ((idx in textOf) ? textOf[idx] : "")
	return text
}

function jfNodeHook(path, nodeType, nodeValue, fromPos, toPos,   idx, rest, after, childIdx, num, field) {
	if (path == "ok") { apiOk = nodeValue ; apiOkSeen = 1 ; return ; }
	if (path == "error") { apiError = nodeValue ; return ; }
	if (index(path, "messages.") != 1) return
	rest = substr(path, length("messages.") + 1)
	idx = rest
	sub(/\..*/, "", idx)
	if (idx !~ /^[0-9]+$/) return
	if (idx + 1 > msgCount) msgCount = idx + 1
	if (rest == idx ".ts") { tsOf[idx] = nodeValue ; return ; }
	if (rest == idx ".user") { userOf[idx] = nodeValue ; return ; }
	if (rest == idx ".bot_id") { botOf[idx] = nodeValue ; return ; }
	if (rest == idx ".subtype") { subOf[idx] = nodeValue ; return ; }
	if (rest == idx ".thread_ts") { threadTsOf[idx] = nodeValue ; return ; }
	if (rest == idx ".text") { textOf[idx] = nodeValue ; return ; }
	if (rest == idx ".reply_count") { replyCountOf[idx] = nodeValue ; return ; }
	if (rest == idx ".latest_reply") { latestReplyOf[idx] = nodeValue ; return ; }
	if (index(rest, idx ".") != 1) return
	after = substr(rest, length(idx) + 2)
	if (after == "edited.user") { editedByOf[idx] = nodeValue ; return ; }
	if (after == "metadata.event_payload.sender") { senderOf[idx] = nodeValue ; return ; }
	if (after == "metadata.event_payload.author_run") { authorRunOf[idx] = nodeValue ; return ; }
	if (after == "metadata.event_payload.addressee_run") { addresseeRunOf[idx] = nodeValue ; return ; }
	if (after == "metadata.event_payload.tracking") { trackingOf[idx] = nodeValue ; return ; }
	if (after == "metadata.event_payload.session") { sessionOf[idx] = nodeValue ; return ; }
	if (index(after, "blocks.") == 1 && after ~ /\.text$/) {
		childIdx = substr(after, length("blocks.") + 1) ; sub(/\..*/, "", childIdx)
		if (childIdx !~ /^[0-9]+$/) return
		blockTextOf[idx] = blockTextOf[idx] ((idx in blockLastOf && blockLastOf[idx] != childIdx) ? "\n" : "") nodeValue
		blockLastOf[idx] = childIdx
		return
	}
	if (index(after, "reply_users.") == 1) { replyUsersOf[idx] = replyUsersOf[idx] " " nodeValue ; return ; }
	if (index(after, "reactions.") == 1) {
		rest = substr(after, length("reactions.") + 1) ; childIdx = rest ; sub(/\..*/, "", childIdx)
		if (childIdx !~ /^[0-9]+$/) return
		num = extCount("reaction", idx) ; if (childIdx + 1 > num) extSet("reaction", idx, childIdx + 1)
		field = substr(rest, length(childIdx) + 2)
		if (field == "name") reactionNameOf[idx, childIdx] = nodeValue
		else if (field == "count") reactionCountOf[idx, childIdx] = nodeValue
		else if (index(field, "users.") == 1) reactionUsersOf[idx, childIdx] = reactionUsersOf[idx, childIdx] (reactionUsersOf[idx, childIdx] == "" ? "" : " ") nodeValue
		return
	}
	if (index(after, "files.") == 1) {
		rest = substr(after, length("files.") + 1) ; childIdx = rest ; sub(/\..*/, "", childIdx)
		if (childIdx !~ /^[0-9]+$/) return
		num = extCount("file", idx) ; if (childIdx + 1 > num) extSet("file", idx, childIdx + 1)
		field = substr(rest, length(childIdx) + 2)
		if (field == "id") fileIdOf[idx, childIdx] = nodeValue
		else if (field == "name") fileNameOf[idx, childIdx] = nodeValue
		else if (field == "size") fileSizeOf[idx, childIdx] = nodeValue
		else if (field == "mimetype") fileTypeOf[idx, childIdx] = nodeValue
		return
	}
	if (index(after, "attachments.") == 1) {
		rest = substr(after, length("attachments.") + 1) ; childIdx = rest ; sub(/\..*/, "", childIdx)
		if (childIdx !~ /^[0-9]+$/) return
		num = extCount("attach", idx) ; if (childIdx + 1 > num) extSet("attach", idx, childIdx + 1)
		field = substr(rest, length(childIdx) + 2)
		if (field == "text") attachTextOf[idx, childIdx] = nodeValue
		else if (field == "from_url" || field == "original_url") attachUrlOf[idx, childIdx] = nodeValue
		return
	}
}

## How many children of one nested array a message carries: awk 3 has no per-key count of its own, and a
## parallel name per array is one more thing to get wrong.
function extCount(kind, idx) { return (extCountOf[kind, idx] == "" ? 0 : extCountOf[kind, idx]) ; }
function extSet(kind, idx, value) { extCountOf[kind, idx] = value ; }

## The message id an unfurl points at, from Slack's own `/p<digits>` form (`…/p1793394716507419`).
function unfurlTarget(url,   digits) {
	if (!match(url, /\/p[0-9]+/)) return ""
	digits = substr(url, RSTART + 2, RLENGTH - 2)
	digits = substr(digits, 1, 10) "." substr(digits, 11)
	return digits
}

{ jfConsumeText($0) ; }

END {
	if (apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: Slack API call failed: ok:false%s\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 1
	}
	for (msgIdx = 0 ; msgIdx < msgCount ; msgIdx++) {
		if (!(msgIdx in tsOf) || tsOf[msgIdx] == "") continue
		mid = tsOf[msgIdx]
		author = (msgIdx in userOf) ? userOf[msgIdx] : ((msgIdx in botOf) ? botOf[msgIdx] : "")
		botId = (msgIdx in botOf) ? botOf[msgIdx] : ""
		par = (msgIdx in threadTsOf) ? threadTsOf[msgIdx] : ""
		text = renderedBody(msgIdx)
		if (!(mid in heldMsg)) {
			emit("msg", mid, author, mid, "", esc(text), botId, ((msgIdx in subOf) ? subOf[msgIdx] : ""), par, ((msgIdx in senderOf) ? senderOf[msgIdx] : ""), ((msgIdx in trackingOf) ? trackingOf[msgIdx] : ""), ((msgIdx in sessionOf) ? sessionOf[msgIdx] : ""), ((msgIdx in authorRunOf) ? authorRunOf[msgIdx] : ""), ((msgIdx in addresseeRunOf) ? addresseeRunOf[msgIdx] : ""), "")
		} else if (esc(text) != heldText[mid]) {
			emit("edit", mid, ((msgIdx in editedByOf) ? editedByOf[msgIdx] : author), "", "", esc(text), "", "", "", "", "", "", "", "", "")
		}
		for (childIdx = 0 ; childIdx < extCount("reaction", msgIdx) ; childIdx++) {
			name = ((msgIdx, childIdx) in reactionNameOf) ? reactionNameOf[msgIdx, childIdx] : ""
			if (name == "") continue
			userCount = split(((msgIdx, childIdx) in reactionUsersOf) ? reactionUsersOf[msgIdx, childIdx] : "", userList, " ")
			for (userIdx = 1 ; userIdx <= userCount ; userIdx++) if (!((mid, userList[userIdx], name) in heldMark)) emit("rx", mid, userList[userIdx], "", "", name, "", "", "", "", "", "", "", "", "")
		}
		for (markKey in heldMark) {
			split(markKey, markKeyParts, SUBSEP)
			if (markKeyParts[1] != mid) continue
			if (!reactedNow(msgIdx, markKeyParts[2], markKeyParts[3])) emit("rx-", mid, markKeyParts[2], "", "", markKeyParts[3], "", "", "", "", "", "", "", "", "")
		}
		threadNow = ((msgIdx in replyCountOf) ? replyCountOf[msgIdx] : "") "\036" ((msgIdx in latestReplyOf) ? latestReplyOf[msgIdx] : "")
		if (threadNow != "\036" && threadNow != ((mid in heldThr) ? heldThr[mid] : "")) emit("thr", mid, "", ((msgIdx in replyCountOf) ? replyCountOf[msgIdx] : ""), ((msgIdx in latestReplyOf) ? latestReplyOf[msgIdx] : ""), "", "", "", "", "", "", "", "", "", "")
		userCount = split(((msgIdx in replyUsersOf) ? replyUsersOf[msgIdx] : ""), userList, " ")
		for (userIdx = 1 ; userIdx <= userCount ; userIdx++) if (userList[userIdx] != "" && !((mid, userList[userIdx]) in heldThru)) emit("thru", mid, userList[userIdx], "", "", "", "", "", "", "", "", "", "", "", "")
		for (childIdx = 0 ; childIdx < extCount("file", msgIdx) ; childIdx++) {
			fileId = ((msgIdx, childIdx) in fileIdOf) ? fileIdOf[msgIdx, childIdx] : ""
			if (fileId == "" || ((mid, fileId) in heldFl)) continue
			emit("fl", mid, "", fileId, (((msgIdx, childIdx) in fileSizeOf) ? fileSizeOf[msgIdx, childIdx] : "") " " (((msgIdx, childIdx) in fileTypeOf) ? fileTypeOf[msgIdx, childIdx] : ""), ((msgIdx, childIdx) in fileNameOf) ? fileNameOf[msgIdx, childIdx] : "", "", "", "", "", "", "", "", "", "")
		}
		for (childIdx = 0 ; childIdx < extCount("attach", msgIdx) ; childIdx++) {
			target = unfurlTarget(((msgIdx, childIdx) in attachUrlOf) ? attachUrlOf[msgIdx, childIdx] : "")
			if (((mid, target) in heldAtt)) continue
			emit("att", mid, "", target, "", esc(((msgIdx, childIdx) in attachTextOf) ? attachTextOf[msgIdx, childIdx] : ""), "", "", "", "", "", "", "", "", "")
		}
	}
}

## Whether the read still carries a mark the store holds: asked of the walk's own collected users.
function reactedNow(idx, user, name,   childIdx, userCount, userList, userIdx) {
	for (childIdx = 0 ; childIdx < extCount("reaction", idx) ; childIdx++) {
		if (((idx, childIdx) in reactionNameOf) && reactionNameOf[idx, childIdx] == name) {
			userCount = split(((idx, childIdx) in reactionUsersOf) ? reactionUsersOf[idx, childIdx] : "", userList, " ")
			for (userIdx = 1 ; userIdx <= userCount ; userIdx++) if (userList[userIdx] == user) return 1
		}
	}
	return 0
}

function emit(kind, mid, userId, v1, v2, extra, bot, subtype, par, sender, track, sess, arun, adrun, body) {
	printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", esc(kind), esc(mid), esc(userId), esc(v1), esc(v2), extra, esc(bot), esc(subtype), esc(par), esc(sender), esc(track), esc(sess), esc(arun), esc(adrun), esc(body)
}
