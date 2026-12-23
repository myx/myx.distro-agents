## Takes the person files and the rig-client files of the contacts store, in any order.
## Gives one row a rig client, in the order its files came: rig-client, client id, contact id, state, fingerprint, workspace label, the tier of its
## contact and the scope tiers of its contact, TAB-separated, `-` for an empty tier. A record is read from its front matter, the lines between the first two `---` lines.
function flush() {
	if ( kind == "contact" && contactId != "" ) { tierOf[contactId] = tier ; scopeOf[contactId] = scope ; }
	if ( kind == "rig-client" && clientId != "" ) {
		count++ ; rowId[count] = clientId ; rowContact[count] = contactId ; rowState[count] = state ; rowPrint[count] = fingerprint ; rowLabel[count] = workspace ;
	}
	kind = "" ; clientId = "" ; contactId = "" ; state = "" ; fingerprint = "" ; workspace = "" ; tier = "" ; scope = "" ;
}
FNR == 1 { flush() ; front = 0 ; }
$0 == "---" { front++ ; next ; }
front != 1 { next ; }
/^type: / { kind = substr($0, 7) ; next ; }
/^client-id: / { clientId = substr($0, 12) ; next ; }
/^contact-id: / { contactId = substr($0, 13) ; next ; }
/^state: / { state = substr($0, 8) ; next ; }
/^fingerprint: / { fingerprint = substr($0, 14) ; next ; }
/^workspace: / { workspace = substr($0, 12) ; next ; }
/^tier: / { tier = substr($0, 7) ; next ; }
/^scope-tiers: / { scope = substr($0, 14) ; next ; }
END {
	flush() ;
	for ( at = 1 ; at <= count ; at++ ) {
		who = rowContact[at] ;
		printf "rig-client\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", rowId[at], who, rowState[at], rowPrint[at], rowLabel[at], ( tierOf[who] == "" ? "-" : tierOf[who] ), ( scopeOf[who] == "" ? "-" : scopeOf[who] ) ;
	}
}
