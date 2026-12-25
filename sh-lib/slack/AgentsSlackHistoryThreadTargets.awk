#!/usr/bin/env awk
# Takes one raw Slack conversations.history JSON response on stdin, run under LC_ALL=C, with optional -v channelId, oldestTs, staleFlag=1, latestFlag=1 and the environment VANE_ID.
# Gives one <channel>:<parent-ts> per parent message with replies that is fresh (latest_reply newer than oldestTs, or oldestTs empty) or a vane hit.
# A vane hit is a parent posted by VANE_ID, one VANE_ID replied in, or one that mentions <@VANE_ID>, and it is skipped when its latest_reply is no newer than oldestTs.
# staleFlag prints each skipped hit as "stale <target>". latestFlag appends " <latest_reply>". Each "## dm=<id>" marker line of a fan-out read starts a document judged on its own.

BEGIN {
	jfLibrary = 1
	jfLax = 1
	msgCount = 0
	apiOk = "true"
	apiOkSeen = 0
	docChannel = channelId
	linesSeen = 0
}

function resetDoc() {
	delete tsOf
	delete replyCountOf
	delete latestReplyOf
	delete userOf
	delete botIdOf
	delete textOf
	delete replyUsersOf
	msgCount = 0
	apiOk = "true"
	apiOkSeen = 0
	linesSeen = 0
}

function jfNodeHook(nodePath, nodeType, nodeValue, fromPos, toPos,   msgIndex, restPath) {
	if (nodePath == "ok") { apiOk = nodeValue; apiOkSeen = 1; return ; }
	if (nodePath == "error") { apiError = nodeValue; return ; }
	if (index(nodePath, "messages.") != 1) return
	restPath = substr(nodePath, length("messages.") + 1)
	msgIndex = restPath
	sub(/\..*/, "", msgIndex)
	if (msgIndex !~ /^[0-9]+$/) return
	if (msgIndex + 1 > msgCount) msgCount = msgIndex + 1

	if (restPath == msgIndex ".ts") { tsOf[msgIndex] = nodeValue; return ; }
	if (restPath == msgIndex ".reply_count") { replyCountOf[msgIndex] = nodeValue; return ; }
	if (restPath == msgIndex ".latest_reply") { latestReplyOf[msgIndex] = nodeValue; return ; }
	if (restPath == msgIndex ".user") { userOf[msgIndex] = nodeValue; return ; }
	if (restPath == msgIndex ".bot_id") { botIdOf[msgIndex] = nodeValue; return ; }
	if (restPath == msgIndex ".text") { textOf[msgIndex] = nodeValue; return ; }
	if (index(restPath, msgIndex ".reply_users.") == 1) {
		replyUsersOf[msgIndex] = (msgIndex in replyUsersOf) ? replyUsersOf[msgIndex] " " nodeValue : nodeValue
		return
	}
}

# A document marker closes the previous document and opens the next. A fan-out prints four such lines for two legs, and flushDoc ignores an empty document.
/^## dm=/ {
	flushDoc()
	resetDoc()
	docChannel = $0
	sub(/^## dm=/, "", docChannel)
	sub(/ .*/, "", docChannel)
	next
}

{ linesSeen++ ; jfConsumeText($0) ; }

# One call per document: from END for the last one and from the marker rule for each before it.
function flushDoc(   msgAt, msgTs, replyCount, latestReply, vaneHit) {
	# A marker with nothing behind it is no document.
	if (linesSeen == 0) return

	if (apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: Slack API call failed: ok:false%s\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 1
	}
	# No `ok` key and no messages means the input was no API response, which is not the same as a channel with no threads.
	if (!apiOkSeen && msgCount == 0) {
		printf("⛔ ERROR: could not parse Slack conversations.history response: no `ok` key and no messages -- input was not a parseable API response (truncated body, error page, or empty read), not a channel with no threads\n") > "/dev/stderr"
		exit 1
	}
	for (msgAt = 0; msgAt < msgCount; msgAt++) {
		msgTs = tsOf[msgAt]
		replyCount = ((msgAt in replyCountOf) ? replyCountOf[msgAt] + 0 : 0)
		latestReply = ((msgAt in latestReplyOf) ? latestReplyOf[msgAt] + 0 : 0)
		if (msgTs == "" || replyCount <= 0) continue

		freshFlag = (oldestTs == "" || latestReply > (oldestTs + 0))

		vaneHit = 0
		if (ENVIRON["VANE_ID"] != "") {
			if ((msgAt in userOf) && userOf[msgAt] == ENVIRON["VANE_ID"]) vaneHit = 1
			if ((msgAt in botIdOf) && botIdOf[msgAt] == ENVIRON["VANE_ID"]) vaneHit = 1
			if ((msgAt in replyUsersOf) && index(" " replyUsersOf[msgAt] " ", " " ENVIRON["VANE_ID"] " ") > 0) vaneHit = 1
			if ((msgAt in textOf) && index(textOf[msgAt], "<@" ENVIRON["VANE_ID"] ">") > 0) vaneHit = 1
		}

		if (!freshFlag && !vaneHit) continue
		## Known stale: the newest reply is at or before the cut-off, so only a vane hit gets here and it is skipped.
		if (!freshFlag && (msgAt in latestReplyOf) && latestReplyOf[msgAt] != "") {
			if (staleFlag) print "stale " docChannel ":" msgTs
			continue
		}
		if (latestFlag && (msgAt in latestReplyOf) && latestReplyOf[msgAt] != "") print docChannel ":" msgTs " " latestReplyOf[msgAt]
		else print docChannel ":" msgTs
	}
}

END {
	flushDoc()
}
