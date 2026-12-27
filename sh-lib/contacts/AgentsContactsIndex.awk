# AgentsContactsIndex.awk -- the one reader of the contact records, over the person files of the store given as the input
# files. One row a record that is asked for, TAB-separated:
#   contact <id> <display-name> <organisation> <reached-by> <matched-on> <scope-tiers> <language> <tier> <suspended>
#   tier is the record's own `tier:` word, `-` with none, so a reader of a row never has to guess it. suspended is that word for a contact with `is-suspended: yes`, else `-`.
#   scope-tiers is the record's `scope=tier,...` list, `-` with none. ENVIRON scopeFilter=<scope> or <scope>=<tier> keeps the records holding that entry.
# The mode (-v lookupMode=):
#   all      every record; ENVIRON orgFilter=<slug> keeps one organisation's, ENVIRON memberName=<name> the ones that member holds. matched-on is `-`.
#   find     the records ENVIRON wantText=<text> names: its id, a name (equal, or contained from three characters), a coordinate (a Slack id, conversation
#            or handle, with or without its team, an e-mail), whichever it is first. ENVIRON teamScope=<scope> keeps the Slack coordinates of that team;
#            ENVIRON memberName=<name> keeps the records that member holds.
#   address  another row, one for each e-mail address of every record: address <e-mail>
#   known    the outbound gate's question: a record ENVIRON memberName=<name> holds with a coordinate EQUAL to ENVIRON wantText=<value> (a Slack id, a Slack
#            conversation id, an e-mail); no name and no handle. ENVIRON teamScope=<scope> keeps the Slack coordinates of that team.
# The record is read as the tool writes it: front matter lines `key: value`, the values of a coordinate a list `a, b`, a Slack entry `<team>:<value>`.

function lowerText(textValue) { return tolower(textValue) ; }
function trimText(textValue) { sub(/^[ \t]+/, "", textValue) ; sub(/[ \t]+$/, "", textValue) ; return textValue ; }
function listHas(listText, itemText,    partCount, partList, partAt) {
	partCount = split(listText, partList, /, */)
	for (partAt = 1 ; partAt <= partCount ; partAt++) if (lowerText(trimText(partList[partAt])) == lowerText(itemText)) return 1
	return 0
}
## A Slack coordinate list: `<team>:<value>` entries. Equal to the wanted text as a whole entry, or by its value, within the team asked for.
function slackHas(listText, textValue,    partCount, partList, partAt, entryText, colonAt, entryTeam, entryValue) {
	partCount = split(listText, partList, /, */)
	for (partAt = 1 ; partAt <= partCount ; partAt++) {
		entryText = trimText(partList[partAt])
		colonAt = index(entryText, ":")
		if (colonAt == 0) continue
		entryTeam = substr(entryText, 1, colonAt - 1) ; entryValue = substr(entryText, colonAt + 1)
		if (teamScope != "" && lowerText(entryTeam) != lowerText(teamScope)) continue
		if (lowerText(entryText) == textValue || lowerText(entryValue) == textValue) return 1
	}
	return 0
}
## A handle list: `<team>:@<handle>`, the `@` optional on either side.
function handleHas(listText, textValue,    partCount, partList, partAt, entryText, colonAt, entryTeam, entryValue, bareHandle) {
	bareHandle = textValue ; sub(/^@/, "", bareHandle)
	partCount = split(listText, partList, /, */)
	for (partAt = 1 ; partAt <= partCount ; partAt++) {
		entryText = trimText(partList[partAt])
		colonAt = index(entryText, ":")
		if (colonAt == 0) continue
		entryTeam = substr(entryText, 1, colonAt - 1) ; entryValue = substr(entryText, colonAt + 1) ; sub(/^@/, "", entryValue)
		if (teamScope != "" && lowerText(entryTeam) != lowerText(teamScope)) continue
		if (lowerText(entryValue) == bareHandle) return 1
	}
	return 0
}
## The record's scope-tiers list holds the entry asked for: `<scope>` (any tier) or `<scope>=<tier>`.
function scopeHas(listText, textValue,    partCount, partList, partAt, entryText, equalsAt) {
	partCount = split(listText, partList, /, */)
	equalsAt = index(textValue, "=")
	for (partAt = 1 ; partAt <= partCount ; partAt++) {
		entryText = lowerText(trimText(partList[partAt]))
		if (equalsAt > 0 ? entryText == lowerText(textValue) : substr(entryText, 1, index(entryText, "=") - 1) == lowerText(textValue)) return 1
	}
	return 0
}
function resetRecord() {
	scopeTiers = "" ; recTier = "" ; recSuspended = "" ; contactId = "" ; contactName = "" ; recOrg = "" ; reachedBy = "" ; slackId = "" ; slackHandle = "" ; slackConv = "" ; emailList = "" ; languageText = ""
	frontState = 0 ; recordSeen = 0
}
function flushRecord(    matchedOn, partCount, partList, partAt) {
	if (! recordSeen || contactId == "") return
	if (lookupMode == "address") {
		partCount = split(emailList, partList, /, */)
		for (partAt = 1 ; partAt <= partCount ; partAt++) printf "address\t%s\n", trimText(partList[partAt])
		return
	}
	matchedOn = "-"
	if (lookupMode == "all" && orgFilter != "" && lowerText(orgOf()) != lowerText(orgFilter)) return
	if (memberName != "" && ! listHas(reachedBy, memberName)) return
	if (scopeFilter != "" && ! scopeHas(scopeTiers, scopeFilter)) return
	if (lookupMode == "find") {
		matchedOn = ""
		if (lowerText(contactId) == wantText) matchedOn = "id"
		else if (lowerText(contactName) == wantText) matchedOn = "name"
		else if (length(wantText) >= 3 && index(lowerText(contactName), wantText) > 0) matchedOn = "name"
		else if (slackHas(slackId, wantText)) matchedOn = "slack-id"
		else if (slackHas(slackConv, wantText)) matchedOn = "slack-conversation"
		else if (handleHas(slackHandle, wantText)) matchedOn = "slack-handle"
		else if (listHas(emailList, wantText)) matchedOn = "email"
		if (matchedOn == "") return
	} else if (lookupMode == "known") {
		matchedOn = ""
		if (slackHas(slackId, wantText)) matchedOn = "slack-id"
		else if (slackHas(slackConv, wantText)) matchedOn = "slack-conversation"
		else if (listHas(emailList, wantText)) matchedOn = "email"
		if (matchedOn == "") return
	}
	## The language the person prefers (- for none recorded), the tier the record holds (- for none) and whether the person is suspended come last, so every reader of the columns before them is unchanged.
	printf "contact\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", contactId, contactName, orgOf(), reachedBy, matchedOn, (scopeTiers == "" ? "-" : scopeTiers), (languageText == "" ? "-" : languageText), (recTier == "" ? "-" : recTier), (recSuspended == "yes" ? "suspended" : "-")
}
function orgOf() { return (recOrg == "none" ? "" : recOrg) ; }
BEGIN { lookupMode = (lookupMode == "" ? "all" : lookupMode) ; wantText = lowerText(ENVIRON["wantText"]) ; teamScope = ENVIRON["teamScope"] ; memberName = ENVIRON["memberName"] ; orgFilter = ENVIRON["orgFilter"] ; scopeFilter = ENVIRON["scopeFilter"] ; resetRecord() ; }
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
		else if (keyText == "organisation") recOrg = valueText
		else if (keyText == "reached-by") reachedBy = valueText
		else if (keyText == "scope-tiers") scopeTiers = valueText
		else if (keyText == "tier") recTier = valueText
		else if (keyText == "is-suspended") recSuspended = valueText
		else if (keyText == "slack-id") slackId = valueText
		else if (keyText == "slack-handle") slackHandle = valueText
		else if (keyText == "slack-conversation") slackConv = valueText
		else if (keyText == "email") emailList = valueText
		else if (keyText == "language") languageText = valueText
	}
}
END { flushRecord() ; }
