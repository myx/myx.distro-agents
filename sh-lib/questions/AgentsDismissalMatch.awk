#!/usr/bin/env awk
##
## AgentsDismissalMatch.awk -- function library, no rules of its own: load it with a
## second `-f` before the program that calls it. Shared by AgentsHarnessWaitDismissed.awk
## (the Wait DISMISSED outcome) and AgentsSlackThreadAnswers.awk (which must not drop a
## dismissal as the waiting member's own post), so both read one rule.
##
## dismissalOf(messageText, memberName) -- 1 when the rendered message <messageText> (its `<ts> | <user> |`
## head line plus the lines under it) dismisses <memberName>, else 0. A dismissal is
## recognised by its TAG, never by the Slack account that posted it: several members
## post under one team bot, so the account, and the `[sender: X]` it carries, cannot
## tell a spawner from its child. The body is exactly DISMISSED (a trailing `.` or `!`
## allowed) in either form:
##   - the team's own send header addressing <memberName>:
##     `[<mark> ]*_<from>_*[ @<alias>] → ...*_<memberName>_*... .` then DISMISSED
##     (what SendMessage with address_to <memberName> and message DISMISSED writes);
##     its author is AgentsSessionContextCommsItems.awk's readHeader author: the
##     first `*_<name>_*` before the arrow, with nothing but a mark before it;
##   - no header, the text `DISMISSED <memberName>` (a person typing it in the thread).
## S6.40: THE RUN A MESSAGE NAMES DECIDES WHO IT REACHES. Where a message carries `[addressee-run: <id>]` and the
## caller gives its own run id (the third argument), any other run is passed over: the match is never by member name
## alone once both runs are known. That is what keeps one run's DISMISSED from ending an unrelated run of the same
## member in another session.
##
## S27.8: THE TWO RUNS, NOT THE TWO MEMBERS, DECIDE THE AUTHOR'S OWN CASE. A run cannot dismiss
## itself, which is the rule above kept exactly. One run of a member CAN dismiss another run of
## that same member, and that is what `[author-run: <id>]` and `[addressee-run: <id>]` say where
## they are present. With neither, only a different member is a dismissal, as it always was.
##
## Every closing `}` is preceded by a `;` (reference/shell.md's awk axiom).
##
function dismissalOf(messageText, memberName, ownRun,   restText, annotationText, senderName, arrowPos, fromPart, authorName, toPart, endPos, bodyText, authorRun, addresseeRun) {
	gsub(/[\r\n\t]+/, " ", messageText) ;
	restText = messageText ;
	sub(/^[0-9]+\.[0-9]+ \| [^|]* \|/, "", restText) ;
	senderName = "" ;
	authorRun = "" ; addresseeRun = "" ;
	while (match(restText, /^ \[[^]]*\]/)) {
		annotationText = substr(restText, RSTART + 1, RLENGTH - 1) ;
		restText = substr(restText, RSTART + RLENGTH) ;
		if (annotationText ~ /^\[sender: /) { senderName = annotationText ; sub(/^\[sender: /, "", senderName) ; sub(/\]$/, "", senderName) ; } ;
		if (annotationText ~ /^\[author-run: /) { authorRun = annotationText ; sub(/^\[author-run: /, "", authorRun) ; sub(/\]$/, "", authorRun) ; } ;
		if (annotationText ~ /^\[addressee-run: /) { addresseeRun = annotationText ; sub(/^\[addressee-run: /, "", addresseeRun) ; sub(/\]$/, "", addresseeRun) ; } ;
	} ;
	sub(/^[ ]+/, "", restText) ;
	sub(/[ ]+$/, "", restText) ;
	## S6.40: A MESSAGE NAMING ANOTHER RUN IS NOT OURS. Where the message carries the run it was for, and the
	## waiter knows its own run, only that run is addressed: a DISMISSED for one run of a member never ends another of
	## that member's, and never one in another session. A message that carries no run is read as it always was.
	if (ownRun != "" && addresseeRun != "" && addresseeRun != ownRun) { return 0 ; } ;
	if (restText ~ ("^DISMISSED " memberName "[.!]?$")) { return (senderName != memberName) ; } ;
	arrowPos = index(restText, " → ") ;
	if (arrowPos == 0) { return 0 ; } ;
	fromPart = substr(restText, 1, arrowPos - 1) ;
	authorName = "" ;
	if (match(fromPart, /\*_[^*]+_\*/) && !(RSTART > 1 && substr(fromPart, 1, RSTART - 1) ~ /[^ ]+ [^ ]/)) { authorName = substr(fromPart, RSTART + 2, RLENGTH - 4) ; } ;
	if (authorName == memberName && ! (authorRun != "" && addresseeRun != "" && authorRun != addresseeRun)) { return 0 ; } ;
	if (authorName == "" && senderName == memberName) { return 0 ; } ;
	toPart = substr(restText, arrowPos + length(" → ")) ;
	endPos = index(toPart, ". ") ;
	if (endPos == 0) { return 0 ; } ;
	bodyText = substr(toPart, endPos + 2) ;
	toPart = substr(toPart, 1, endPos - 1) ;
	sub(/^[ ]+/, "", bodyText) ;
	if (index(toPart, "*_" memberName "_*") == 0) { return 0 ; } ;
	return (bodyText ~ /^DISMISSED[.!]?$/) ;
} ;
##
## memberSendHeaderLength(headerText) -- the length of the send header <headerText> starts with, its
## closing `. ` or line end included; 0 where it starts with none. The header is exactly
## what the member send writes ahead of the body (AgentsTools.MemberCommsSlack.decl.include):
## before the arrow nothing but an optional mark, the sender, and its alias where that is
## not the sender's own name, which the header says once. With no alias beside the name the
## mark is held to what a mark is, a `:shortcode:` or a sign that is no plain letter, so a
## line of somebody's own words is never taken for a header. Here for
## AgentsSlackThreadAnswers.awk, which reads a question's number as the first word after
## that header: every caller of that reader loads this file ahead of it, a Wait started
## before this function was written included. AgentsEscalationVerdict.awk's
## sendHeaderLength is the same rule, kept there because that reader is run with no
## library loaded.
##
function memberSendHeaderLength(headerText,   arrowAt, fromPart, toPart, endAt) {
	arrowAt = index(headerText, " → ") ;
	if (arrowAt == 0) { return 0 ; } ;
	fromPart = substr(headerText, 1, arrowAt - 1) ;
	## The author line may end in the origin routine of the sending run, ` (work-duty)`, after the alias or after a bare name (AgentsTools.InternOpCommsSlackSend.exec.include).
	if (fromPart !~ /^([^ ]+ )?\*_[^*]+_\* @[^ ]+( \([^)]*\))?$/ && fromPart !~ /^((:[A-Za-z0-9_+-]+:|[^ -~]+) )?\*_[^*]+_\*( \([^)]*\))?$/) { return 0 ; } ;
	toPart = substr(headerText, arrowAt + length(" → ")) ;
	endAt = index(toPart, ". ") ;
	if (endAt > 0) { return arrowAt + length(" → ") + endAt ; } ;
	return (substr(toPart, length(toPart), 1) == ".") ? length(headerText) : 0 ;
} ;
