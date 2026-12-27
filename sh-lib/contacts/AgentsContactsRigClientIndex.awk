## Takes the person files and the rig-client files of the contacts store, in any order.
## Gives one row a rig client, in the order its files came: rig-client, client id, contact id, state, fingerprint, workspace label, the tier of its
## contact and the scope tiers of its contact, TAB-separated, `-` for an empty tier and for a suspended contact. A record is read from its front matter, the lines between the first two `---` lines.
function indexFlush() {
	if ( indexKind == "contact" && contactId != "" && !indexSuspended ) { tierOf[contactId] = indexTier ; scopeOf[contactId] = indexScope ; }
	if ( indexKind == "rig-client" && clientId != "" ) {
		indexCount++ ; rowId[indexCount] = clientId ; rowContact[indexCount] = contactId ; rowState[indexCount] = indexState ; rowPrint[indexCount] = indexFingerprint ; rowLabel[indexCount] = indexWorkspace ;
	}
	indexKind = "" ; clientId = "" ; contactId = "" ; indexState = "" ; indexFingerprint = "" ; indexWorkspace = "" ; indexTier = "" ; indexScope = "" ; indexSuspended = 0 ;
}
FNR == 1 { indexFlush() ; indexFront = 0 ; }
$0 == "---" { indexFront++ ; next ; }
indexFront != 1 { next ; }
/^type: / { indexKind = substr($0, 7) ; next ; }
/^client-id: / { clientId = substr($0, 12) ; next ; }
/^contact-id: / { contactId = substr($0, 13) ; next ; }
/^state: / { indexState = substr($0, 8) ; next ; }
/^fingerprint: / { indexFingerprint = substr($0, 14) ; next ; }
/^workspace: / { indexWorkspace = substr($0, 12) ; next ; }
/^is-suspended: yes$/ { indexSuspended = 1 ; next ; }
/^tier: / { indexTier = substr($0, 7) ; next ; }
/^scope-tiers: / { indexScope = substr($0, 14) ; next ; }
END {
	indexFlush() ;
	for ( indexAt = 1 ; indexAt <= indexCount ; indexAt++ ) {
		indexWho = rowContact[indexAt] ;
		printf "rig-client\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", rowId[indexAt], indexWho, rowState[indexAt], rowPrint[indexAt], rowLabel[indexAt], ( tierOf[indexWho] == "" ? "-" : tierOf[indexWho] ), ( scopeOf[indexWho] == "" ? "-" : scopeOf[indexWho] ) ;
	}
}
