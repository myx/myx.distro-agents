#!/usr/bin/awk -f
##
## AgentsHarnessWaitDismissed.awk -- finds a dismissal among the messages a Wait
## returned, for AgentsUniversalHarness.sh's AgentsHarnessToolWait. Input: the wait's
## own stdout. `dismissalMember=<member>` in the environment: the member waiting, a name,
## so through ENVIRON and never -v. Needs AgentsDismissalMatch.awk loaded first:
## `dismissalMember=<member> awk -f AgentsDismissalMatch.awk -f <this>`.
##
## A message is one `<ts> | <user> |...` line plus the lines under it (a Slack text
## keeps its newlines), up to the next message, a `WAIT-` line, or one of the lines the wait
## itself puts around what arrived (`# --- what that source holds now follows ---`,
## `# --- end ---`), which are never part of a message. Whether it dismisses
## <agent> is AgentsDismissalMatch.awk's dismissalOf: tagged to <agent> (the send
## header's addressees, or `DISMISSED <agent>` typed), whichever account posted it;
## only one authored by <agent> itself is ignored. A DISMISSED addressed to someone
## else, or to nobody, dismisses no one: a shared session thread holds several members.
##
## `dismissalRun=<spawn id>` in the environment: the run that is waiting, where it is known. A message that names another
## run (its `[addressee-run: <id>]`) reaches that one and not this, so one member's DISMISSED in one session never
## ends another of that member's runs.
##
## A message of the session chat file comes in its own form: the header `<iso-time> <from> -> <to>:` and its body, as the
## `chat:` source of a Wait returns it. It dismisses <agent> by the same rule: the header addresses <agent> and the body is exactly
## DISMISSED (a trailing `.` or `!` allowed), or the body is `DISMISSED <agent>`; one from <agent> itself dismisses no one. A chat block
## ends where the next header, a `WAIT-` line or one of the wait's own lines (above) begins.
##
## Prints the dismissing message's `<ts> | <user>` (`<iso-time> | <from>` for a chat block) and exits 0; exits 1 when none.
## Every closing `}` is preceded by a `;` (reference/shell.md's awk axiom).
##
BEGIN { agentName = ENVIRON["dismissalMember"] ; ownRun = ENVIRON["dismissalRun"] ; } ;
function flushMessage(   chatFrom, chatTo, chatText) {
	if (curMessage != "" && dismissalOf(curMessage, agentName, ownRun)) { print headText ; foundFlag = 1 ; exit 0 ; } ;
	curMessage = "" ;
	if (chatHead != "") {
		chatFrom = chatHead ;
		sub(/^[^ ]* /, "", chatFrom) ;
		chatTo = chatFrom ;
		sub(/ -> .*$/, "", chatFrom) ;
		sub(/^.* -> /, "", chatTo) ;
		sub(/:$/, "", chatTo) ;
		## S27.8: the tags come off BOTH sides before either is read as a name, so the author's own
		## run and the addressee's own run are two facts, not one read twice.
		chatTags = chatFrom ;
		if (match(chatTo, /\[[^]]*\]/)) { chatTags = chatTags " " substr(chatTo, RSTART + 1, RLENGTH - 2) ; } ;
		chatAuthorRun = "" ; chatAddresseeRun = "" ;
		if (match(chatTags, /(^|[^a-z-])author-run=[^] ,]+/)) { chatAuthorRun = substr(chatTags, RSTART, RLENGTH) ; sub(/^.*author-run=/, "", chatAuthorRun) ; } ;
		if (match(chatTags, /(^|[^a-z-])addressee-run=[^] ,]+/)) { chatAddresseeRun = substr(chatTags, RSTART, RLENGTH) ; sub(/^.*addressee-run=/, "", chatAddresseeRun) ; } ;
		sub(/ ?\[[^]]*\]/, "", chatFrom) ;
		sub(/ ?\[[^]]*\]/, "", chatTo) ;
		chatText = chatBody ;
		gsub(/^[ \t\r\n]+|[ \t\r\n]+$/, "", chatText) ;
		## S6.40: a block that names a run other than this one is not for it, whatever member it names.
		chatForOther = (ownRun != "" && chatAddresseeRun != "" && chatAddresseeRun != ownRun) ;
		## S27.8: the chat entry is written by the tooling, so it carries both runs. A run is no
		## dismissal of itself, and one run of a member does dismiss another run of that member.
		if (!chatForOther && chatText ~ /^DISMISSED /) {
			chatTarget = chatText ;
			sub(/^DISMISSED /, "", chatTarget) ;
			sub(/[.!]?$/, "", chatTarget) ;
			if (chatTarget == agentName && ! (chatAuthorRun != "" && chatAuthorRun == chatAddresseeRun)) {
				headText = chatHead ;
				sub(/ .*$/, "", headText) ;
				print headText " | " chatFrom ;
				foundFlag = 1 ;
				exit 0 ;
			} ;
		} ;
		if (chatFrom != agentName || (chatAuthorRun != "" && chatAddresseeRun != "" && chatAuthorRun != chatAddresseeRun)) {
			if (!chatForOther && ((chatText ~ /^DISMISSED[.!]?$/ && (("," chatTo ",") ~ ("," agentName ","))) || chatText ~ ("^DISMISSED " agentName "[.!]?$"))) {
				headText = chatHead ;
				sub(/ .*$/, "", headText) ;
				print headText " | " chatFrom ;
				foundFlag = 1 ;
				exit 0 ;
			} ;
		} ;
	} ;
	chatHead = "" ;
	chatBody = "" ;
} ;
/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z .* -> .*:$/ {
	flushMessage() ;
	chatHead = $0 ;
	next ;
} ;
/^[0-9]+\.[0-9]+ \| / {
	flushMessage() ;
	curMessage = $0 ;
	headText = $0 ;
	if (match(headText, /^[0-9]+\.[0-9]+ \| [^|]* \|/)) { headText = substr(headText, 1, RLENGTH - 2) ; } ;
	next ;
} ;
/^WAIT-/ { flushMessage() ; next ; } ;
$0 == "# --- what that source holds now follows ---" || $0 == "# --- end ---" { flushMessage() ; next ; } ;
curMessage != "" { curMessage = curMessage "\n" $0 ; next ; } ;
chatHead != "" { chatBody = chatBody "\n" $0 ; } ;
END {
	if (!foundFlag) { flushMessage() ; } ;
	if (!foundFlag) { exit 1 ; } ;
} ;
