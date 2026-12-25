## Takes the person files and the rig-client files of the contacts store, in any order.
## Gives one row a rig client, in the order its files came: rig-client, client id, contact id, state, fingerprint, workspace label, the tier of its
## contact and the scope tiers of its contact, TAB-separated, `-` for an empty tier. A record is read from its front matter, the lines between the first two `---` lines.
function indexFlush() {
	if ( indexKind == "contact" && contactId != "" ) { tierOf[contactId] = indexTier ; scopeOf[contactId] = indexScope ; }
	if ( indexKind == "rig-client" && clientId != "" ) {
		indexCount++ ; rowId[indexCount] = clientId ; rowContact[indexCount] = contactId ; rowState[indexCount] = indexState ; rowPrint[indexCount] = indexFingerprint ; rowLabel[indexCount] = indexWorkspace ;
	}
	indexKind = "" ; clientId = "" ; contactId = "" ; indexState = "" ; indexFingerprint = "" ; indexWorkspace = "" ; indexTier = "" ; indexScope = "" ;
}
FNR == 1 { indexFlush() ; indexFront = 0 ; }
$0 == "---" { indexFront++ ; next ; }
indexFront != 1 { next ; }
/^type: / { indexKind = substr($0, 7) ; next ; }
/^client-id: / { clientId = substr($0, 12) ; next ; }
/^contact-id: / { contactId = substr($0, 13) ; next ; }
/^indexState: / { indexState = substr($0, 8) ; next ; }
/^indexFingerprint: / { indexFingerprint = substr($0, 14) ; next ; }
/^indexWorkspace: / { indexWorkspace = substr($0, 12) ; next ; }
/^indexTier: / { indexTier = substr($0, 7) ; next ; }
/^indexScope-tiers: / { indexScope = substr($0, 14) ; next ; }
END {
	indexFlush() ;
	for ( indexAt = 1 ; indexAt <= indexCount ; indexAt++ ) {
		indexWho = rowContact[indexAt] ;
		printf "rig-client\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", rowId[indexAt], indexWho, rowState[indexAt], rowPrint[indexAt], rowLabel[indexAt], ( tierOf[indexWho] == "" ? "-" : tierOf[indexWho] ), ( scopeOf[indexWho] == "" ? "-" : scopeOf[indexWho] ) ;
	}
}
