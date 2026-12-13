# AgentsContactsSlackIndex.awk -- the kept contacts index: one row a Slack id, TAB-separated:
#   <slack-id> <TAB> <mark record> <TAB> <tier> <TAB> <scope-tiers> <TAB> <organisation> <TAB> <email> <TAB> <contact-id>
# mark record is what the sender mark shows for the id: <name or id>, <org or "no organisation">, contact <id>[, <tier>][, writes in <lang>].
# tier, scope-tiers and organisation are the record's own words, `-` with none. Read by AgentsToolsContactsQuerySlackIndex, kept in contacts-keys.kept.
function reset() { id = "" ; name = "" ; org = "" ; tier = "" ; scope = "" ; lang = "" ; email = "" ; slack = "" ; front = 0 ; seen = 0 ; }
function flush(   count, parts, at, entry, colon, value, mark) {
	if (! seen || id == "") return
	count = split(slack, parts, /, */)
	for (at = 1 ; at <= count ; at++) {
		entry = parts[at] ; colon = index(entry, ":")
		if (colon == 0) continue
		value = substr(entry, colon + 1)
		if (value !~ /^U[A-Z0-9]+$/) continue
		mark = (name != "" ? name : id) ", " (org != "" ? org : "no organisation") ", contact " id
		if (tier != "") mark = mark ", " tier
		if (lang != "" && lang != "-") mark = mark ", writes in " lang
		printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\n", value, mark, (tier == "" ? "-" : tier), (scope == "" ? "-" : scope), (org == "" ? "-" : org), (email == "" ? "-" : email), id
	}
}
BEGIN { reset() ; }
FNR == 1 { flush() ; reset() ; }
{
	if (FNR == 1) { if ($0 == "---") front = 1 ; next ; }
	if (front == 1) {
		if ($0 == "---") { front = 2 ; next ; }
		at = index($0, ": ")
		if (at == 0) next
		key = substr($0, 1, at - 1) ; value = substr($0, at + 2)
		if (key == "type" && value == "contact") seen = 1
		else if (key == "contact-id") id = value
		else if (key == "display-name") name = value
		else if (key == "organisation") org = value
		else if (key == "tier") tier = value
		else if (key == "scope-tiers") scope = value
		else if (key == "language") lang = value
		else if (key == "email") email = value
		else if (key == "slack-id") slack = slack ", " value
	}
}
END { flush() ; }
