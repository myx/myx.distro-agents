#!/usr/bin/env awk
# Takes one single-line Slack conversations.info JSON response on stdin, run under LC_ALL=C.
# Gives the `channel.user` of a DM as one line, and nothing for a channel or an mpim. Exit 1 on ok:false or input that is no API response.
# The response is parsed by full key path, so `channel.latest.user` and the bot profile user are never taken for the counterparty.

BEGIN {
	jfLibrary = 1
	jfLax = 1
	apiOk = "true"
	apiOkSeen = 0
	channelSeen = 0
	isIm = ""
	counterpartyId = ""
}

## Full-path equality only, and the fields are judged in END because Slack does not fix their order.
function jfNodeHook(nodePath, nodeType, nodeValue, fromPos, toPos) {
	if (nodePath == "ok") { apiOk = nodeValue; apiOkSeen = 1; return; }
	if (nodePath == "error") { apiError = nodeValue; return; }
	if (nodePath == "channel.id") { channelSeen = 1; return; }
	if (nodePath == "channel.is_im") { isIm = nodeValue; return; }
	if (nodePath == "channel.user") { counterpartyId = nodeValue; return; }
}

{ jfConsumeText($0) ; }

END {
	if (apiOkSeen && apiOk == "false") {
		printf("⛔ ERROR: Slack API call failed: ok:false%s\n", (apiError != "" ? " error=" apiError : "")) > "/dev/stderr"
		exit 1
	}
	# No `ok` key and no channel object means the input was no API response, which is not the same as no counterparty.
	if (!apiOkSeen && !channelSeen) {
		printf("⛔ ERROR: could not parse Slack conversations.info response: no `ok` key and no channel object -- input was not a parseable API response (truncated body, error page, or empty read), not a conversation without a counterparty\n") > "/dev/stderr"
		exit 1
	}

	# A DM says is_im:true and carries channel.user. Anything else prints nothing.
	if (isIm == "true" && counterpartyId != "") print counterpartyId
}
