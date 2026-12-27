# AgentsContactsSlackIndex.awk -- the kept contacts index: one row a Slack id, TAB-separated:
#   <slack-id> <TAB> <mark record> <TAB> <tier> <TAB> <scope-tiers> <TAB> <organisation> <TAB> <email> <TAB> <contact-id>
# mark record is what the sender mark shows for the id: <name or id>, <org or "no organisation">, contact <id>[, <tier>][, writes in <lang>].
# tier, scope-tiers and organisation are the record's own words, `-` with none. A suspended contact has tier-moot and no scope tier, and its mark says `suspended` for the tier. Read by AgentsToolsContactsQuerySlackIndex, kept in contacts-keys.kept.
function resetRecord() { contactId = "" ; contactName = "" ; orgName = "" ; tierWord = "" ; scopeTiers = "" ; isSuspended = 0 ; langText = "" ; emailText = "" ; slackList = "" ; frontState = 0 ; recordSeen = 0 ; }
function flushRecord(   partCount, partList, partAt, entryText, colonAt, entryValue, markText) {
	if (! recordSeen || contactId == "") return
	if (isSuspended) { tierWord = "tier-moot" ; scopeTiers = "" ; }
	partCount = split(slackList, partList, /, */)
	for (partAt = 1 ; partAt <= partCount ; partAt++) {
		entryText = partList[partAt] ; colonAt = index(entryText, ":")
		if (colonAt == 0) continue
		entryValue = substr(entryText, colonAt + 1)
		if (entryValue !~ /^U[A-Z0-9]+$/) continue
		markText = (contactName != "" ? contactName : contactId) ", " (orgName != "" ? orgName : "no organisation") ", contact " contactId
		if (tierWord != "") markText = markText ", " (isSuspended ? "suspended" : tierWord)
		if (langText != "" && langText != "-") markText = markText ", writes in " langText
		printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\n", entryValue, markText, (tierWord == "" ? "-" : tierWord), (scopeTiers == "" ? "-" : scopeTiers), (orgName == "" ? "-" : orgName), (emailText == "" ? "-" : emailText), contactId
	}
}
BEGIN { resetRecord() ; }
FNR == 1 { flushRecord() ; resetRecord() ; }
{
	if (FNR == 1) { if ($0 == "---") frontState = 1 ; next ; }
	if (frontState == 1) {
		if ($0 == "---") { frontState = 2 ; next ; }
		sepAt = index($0, ": ")
		if (sepAt == 0) next
		keyText = substr($0, 1, sepAt - 1) ; valueText = substr($0, sepAt + 2)
		if (keyText == "type" && valueText == "contact") recordSeen = 1
		else if (keyText == "contact-id") contactId = valueText
		else if (keyText == "display-name") contactName = valueText
		else if (keyText == "organisation") orgName = valueText
		else if (keyText == "is-suspended") isSuspended = (valueText == "yes")
		else if (keyText == "tier") tierWord = valueText
		else if (keyText == "scope-tiers") scopeTiers = valueText
		else if (keyText == "language") langText = valueText
		else if (keyText == "email") emailText = valueText
		else if (keyText == "slack-id") slackList = slackList ", " valueText
	}
}
END { flushRecord() ; }
