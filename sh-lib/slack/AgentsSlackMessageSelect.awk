#!/usr/bin/env awk
# Takes one Slack conversations.replies or conversations.history JSON response on stdin and -v wantTs=<ts>, run under LC_ALL=C.
# Gives the same response narrowed to the one message whose own ts equals wantTs, byte-verbatim, as {"ok":true,"messages":[<message>]}.
# Exit 0 found, 1 the response parsed and no message has that ts, 2 ok:false or no usable response. The walk is sh-lib/harness/AgentsHarnessJsonField.awk.

BEGIN {
	jfLibrary = 1
	jfLax = 1
	msgCount = 0
	apiOk = "true"
	apiOkSeen = 0
	fatalCode = 0
	if ((wantTs "") == "") {
		printf("⛔ ERROR: AgentsSlackMessageSelect.awk: -v wantTs=<ts> is required -- this script selects one message by its own exact ts and has nothing to select without one\n") > "/dev/stderr"
		fatalCode = 2
		exit 2
	}
}

## The index of a direct element of the top-level messages array, else empty: a nested object is no message.
function messageIndexOfPath(nodePath,   restPath) {
	if (index(nodePath, "messages.") != 1) return ""
	restPath = substr(nodePath, length("messages.") + 1)
	if (restPath !~ /^[0-9]+$/) return ""
	return restPath
}

## Every node in document order: the response ok and error, each message ts, and each message object source bytes from the engine offsets.
function jfNodeHook(nodePath, nodeType, nodeValue, fromPos, toPos,   msgIndex, restPath, msgIdx) {
	if (nodeType == "s" || nodeType == "n" || nodeType == "t" || nodeType == "f" || nodeType == "z") {
		if (nodePath == "ok") { apiOk = nodeValue; apiOkSeen = 1; return; }
		if (nodePath == "error") { apiError = nodeValue; return; }
		if (index(nodePath, "messages.") != 1) return
		restPath = substr(nodePath, length("messages.") + 1)
		msgIndex = restPath
		sub(/\..*/, "", msgIndex)
		if (msgIndex !~ /^[0-9]+$/) return
		if (msgIndex + 1 > msgCount) msgCount = msgIndex + 1
		if (restPath == msgIndex ".ts") { tsOf[msgIndex] = nodeValue; return; }
		return
	}
	if (nodeType != "{") return
	msgIdx = messageIndexOfPath(nodePath)
	if (msgIdx == "") return
	rawOf[msgIdx] = jfSlice(fromPos, toPos)
	if (msgIdx + 1 > msgCount) msgCount = msgIdx + 1
}

{ jfConsumeText($0) ; }

END {
	## A refusal made in BEGIN is not decided again here.
	if (fatalCode != 0) exit fatalCode

	## Exit 2 when Slack answered ok:false.
	if (apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: AgentsSlackMessageSelect.awk: Slack API call failed: ok:false%s\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 2
	}

	## Exit 2 when the input is no API response: no `ok` key and no messages.
	if (!apiOkSeen && msgCount == 0) {
		printf("⛔ ERROR: AgentsSlackMessageSelect.awk: could not parse the Slack response: no `ok` key and no messages -- the input was not a parseable API response (truncated body, error page, or empty read), NOT a conversation with nothing in it\n") > "/dev/stderr"
		exit 2
	}

	## Exit 0 on the element whose ts is the one asked for.
	for (msgAt = 0; msgAt < msgCount; msgAt++) {
		if (!(msgAt in rawOf)) continue
		if ((tsOf[msgAt] "") != (wantTs "")) continue
		printf("{\"ok\":true,\"messages\":[%s]}\n", rawOf[msgAt])
		exit 0
	}

	## Exit 1 when no element carries it: a failed read, never an empty conversation.
	printf("⛔ ERROR: AgentsSlackMessageSelect.awk: COULD NOT READ message ts=%s -- the call succeeded and returned %d message(s), none of them carrying that ts. This is a failed read, NOT an empty conversation: nothing here supports concluding that the message does not exist.\n", wantTs, msgCount) > "/dev/stderr"
	exit 1
}
