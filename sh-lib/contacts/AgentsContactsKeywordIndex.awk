# AgentsContactsKeywordIndex.awk -- the kept index of the keywords, over the person files of the store: one row a keyword of a contact, TAB-separated:
#   <keyword> <TAB> <contact-id> <TAB> <display-name, or the id with none>
# Read by AgentsToolsContactsKeywordHolders, kept in contacts-keywords.kept.
function flushRecord(   itemCount, itemList, itemAt) {
	if (! recordSeen || contactId == "") return
	itemCount = split(keywordText, itemList, /, */)
	for (itemAt = 1 ; itemAt <= itemCount ; itemAt++) printf "%s\t%s\t%s\n", itemList[itemAt], contactId, (contactName != "" ? contactName : contactId)
}
FNR == 1 { flushRecord() ; contactId = "" ; contactName = "" ; keywordText = "" ; recordSeen = 0 ; inFront = ($0 == "---") ; next ; }
! inFront { next ; }
$0 == "---" { inFront = 0 ; next ; }
/^type: contact$/ { recordSeen = 1 ; }
/^contact-id: / { contactId = substr($0, 13) ; }
/^display-name: / { contactName = substr($0, 15) ; }
/^keywords: / { keywordText = substr($0, 11) ; }
END { flushRecord() ; }
