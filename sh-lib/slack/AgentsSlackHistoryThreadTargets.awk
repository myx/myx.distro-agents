#!/usr/bin/env awk

# Reads one raw Slack conversations.history JSON response on stdin and
# prints one <channel>:<parent-ts> target per parent message whose thread
# activity is worth a follow-up conversations.replies read.
#
# Selection rule (a parent message with reply_count > 0 is emitted when
# ANY of the following hold):
# - "fresh": if -v oldestTs=<ts> is provided, latest_reply is newer than oldestTs
#   (if oldestTs is empty, every thread-having parent counts as fresh)
# - "vane hit": the environment VANE_ID=<user-or-bot-id> is set (Vane's own resolved
#   Slack id) AND the parent message was posted by VANE_ID, OR VANE_ID appears
#   in the parent's own reply_users array (Vane already replied in this
#   thread), OR the parent's own text contains a literal "<@VANE_ID>" mention
#   (Vane was tagged in this thread's parent). A vane-hit bypasses the
#   freshness gate ONLY where the parent carries no latest_reply to judge it
#   by. A thread whose latest reply is known to be no newer than --oldest
#   holds nothing a cut-off read could show: expanding it cost one
#   conversations.replies read (limit=999) whose every message the caller's
#   own trim then dropped.
#
# -v staleFlag=1 also prints each such skipped vane-hit thread, as
# "stale <channel>:<parent-ts>", so a caller can count it as assessed rather
# than unread. Without it nothing is printed for them.
#
# -v latestFlag=1 appends " <latest_reply>" to each printed target whose parent
# states one, so a caller can rank threads by recency before reading any.
#
# This is intentionally a best-effort widening of the watched-channel sweep,
# not a global mention search: it only sees parent messages present in the
# current conversations.history page. Older untracked thread parents outside
# that page remain undiscoverable without a separate search-capable token/mech
# -- true workspace-wide "tagged anywhere" coverage needs a user token with
# search:read (not currently confirmed available) and is out of this file's
# reach regardless of the vaneId widening above.
#
# MULTI-DOCUMENT INPUT: a human-owner fan-out read (AgentsToolsCommsSlackCheck's
# own two-DM merge, --raw mode) concatenates TWO separate conversations.history
# responses on stdin, each preceded by its own "## dm=<id> identity=<name> ..."
# marker line -- one already present in that data, not added by this script.
# Every per-message array below is scoped to the CURRENT document and reset at
# each such marker (flushDoc/resetDoc) so a second document's message index 0
# can never silently overwrite the first's. A single-document input (every
# caller besides the human-owner fan-out) carries no marker at all, so the
# whole input stays one implicit document and behaves exactly as before.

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

# DOCUMENT-BOUNDARY MARKER. Matched BEFORE the catch-all parse rule below --
# same ordering convention InternOpSessionContextScan.include's own
# commsCutoffTrimAwkProgram uses for its heading rule ("must precede the
# buffering rule, so a heading closes the PREVIOUS block and then lands in
# the new one"): a marker here closes the PREVIOUS document (flushDoc, which
# is a safe no-op if nothing has been accumulated yet -- see linesSeen below)
# and opens the new one.
#
# MATCHES MORE THAN THE ONE MARKER PER DOCUMENT, ON PURPOSE, NOT BY ACCIDENT:
# AgentsToolsCommsSlackCheck's own --raw fan-out output actually carries FOUR
# "## dm=" lines for a two-leg read, not two -- a provenance summary line
# per leg ("## dm=<id> ... status=ok"), printed before ANY blob content,
# followed by the inline marker immediately before each leg's own raw JSON
# ("## dm=<id> ... (this DM's own raw API response follows)"). Verified
# against the real emission order in AgentsTools.CommsSlack.decl.include.
# Both shapes share the "## dm=<id>" prefix this rule matches, and the extra,
# earlier (provenance) matches are harmless: flushDoc()'s own linesSeen guard
# makes closing an empty/not-yet-started document a no-op, so the two
# provenance-line hits before any real content simply update docChannel and
# do nothing else, and the real flush only fires once actual message content
# has been parsed under that channel.
/^## dm=/ {
	flushDoc()
	resetDoc()
	docChannel = $0
	sub(/^## dm=/, "", docChannel)
	sub(/ .*/, "", docChannel)
	next
}

{ linesSeen++ ; jfConsumeText($0) ; }

# One call per document: from END for the only/last document, and from the
# marker rule above for every document before the last. `channelId`, the
# externally-passed -v value, is untouched here -- it is BEGIN's own initial
# value for docChannel and stays authoritative for the entire input on any
# single-document (no marker) call, exactly reproducing prior behaviour.
function flushDoc(   msgAt, msgTs, replyCount, latestReply, vaneHit) {
	# Nothing accumulated since the last reset (or since start) -- a
	# boundary marker with no real content behind it, never a document to
	# validate or report on. See the marker rule's own comment for why this
	# fires harmlessly on the provenance-line matches.
	if (linesSeen == 0) return

	if (apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: Slack API call failed: ok:false%s\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 1
	}
	# COULD-NOT-PARSE, distinct from "parsed fine, nothing to report".
	# Every real conversations.history response carries an `ok` key, so
	# reaching this point having seen no `ok` at all for THIS document means
	# the input was not the JSON this script parses -- a truncated body, an
	# HTML error page, an empty read. Without this, all three returned rc 0
	# with no output and were indistinguishable from a channel that simply
	# has no threads, which then propagated as a confident "no open
	# threads" upstream.
	#
	# `msgCount == 0` is required alongside it, not optional: the recogniser
	# must not fire on input that clearly DID parse. A response whose
	# messages array came through is parsed input by definition, so a
	# missing `ok` there is a Slack-side shape change to notice separately,
	# not a parse failure to abort on -- and aborting would throw away
	# messages already extracted.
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
		## Known stale: the newest reply is at or before the cut-off, so the
		## thread read would be trimmed to nothing. Only a vane hit gets here.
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
