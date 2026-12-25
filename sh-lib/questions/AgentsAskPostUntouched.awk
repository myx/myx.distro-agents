#!/usr/bin/env awk

# Reads one Slack thread (conversations.replies, one JSON line on stdin, LC_ALL=C, loaded after
# AgentsHarnessJsonField.awk) and says whether anybody but the asking accounts took part in the posts of
# one question: -v fromTs=<ts of the question's first post> -v askedAccounts=" <account> <account> ".
# The first line is UNTOUCHED, ENGAGED or UNREAD. UNTOUCHED is followed by the ts of every message the
# asking accounts posted after the question, a line each: the tooling's own updates and reminders.
# A message before the question is never looked at. After it, a message or a reaction of any other account
# is ENGAGED. A thread that was not read whole, or does not hold the question, is UNREAD.
# Field order in Slack's responses is not depended on: each message is held whole and judged at the end.
# AgentsTools.AskPost.decl.include (AgentsToolsAskPostUntouched) is its one caller.

BEGIN { jfLibrary = 1 ; jfLax = 1 ; }

function jfNodeHook(nodePath, nodeType, nodeValue, fromPos, toPos,   restPath, msgIdx) {
	if (nodePath == "ok") { okSeen = nodeValue ; return ; }
	if (nodePath == "has_more") { moreSeen = nodeValue ; return ; }
	if (index(nodePath, "messages.") != 1) return ;
	restPath = substr(nodePath, length("messages.") + 1) ;
	msgIdx = restPath ;
	sub(/\..*/, "", msgIdx) ;
	if (msgIdx !~ /^[0-9]+$/) return ;
	if (msgIdx + 1 > msgCount) msgCount = msgIdx + 1 ;
	if (restPath == msgIdx ".ts") { tsOf[msgIdx] = nodeValue ; return ; }
	if (restPath == msgIdx ".user") { userOf[msgIdx] = nodeValue ; return ; }
	if (restPath ~ /^[0-9]+\.reactions\.[0-9]+\.users\.[0-9]+$/ || restPath ~ /^[0-9]+\.reply_users\.[0-9]+$/) { crowdOf[msgIdx] = crowdOf[msgIdx] " " nodeValue ; }
}

{ jfConsumeText($0) ; }

END {
	if (okSeen != "true" || moreSeen == "true") { print "UNREAD" ; exit ; }
	for (walkIdx = 0 ; walkIdx < msgCount ; walkIdx++) {
		if (! (walkIdx in tsOf) || (tsOf[walkIdx] "") < (fromTs "")) continue ;
		if ((tsOf[walkIdx] "") == (fromTs "")) fromSeen = 1 ;
		split(crowdOf[walkIdx], crowdWho, " ") ;
		for (crowdPos in crowdWho) { if (index(askedAccounts, " " crowdWho[crowdPos] " ") == 0) engagedSeen = 1 ; }
		if (index(askedAccounts, " " userOf[walkIdx] " ") == 0) engagedSeen = 1 ;
		else if ((tsOf[walkIdx] "") > (fromTs "")) replyList = replyList tsOf[walkIdx] "\n" ;
	}
	if (engagedSeen) { print "ENGAGED" ; exit ; }
	if (! fromSeen) { print "UNREAD" ; exit ; }
	printf "UNTOUCHED\n%s", replyList ;
}
