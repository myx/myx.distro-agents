#!/usr/bin/env awk

# Takes -v orgDir and the organisation records and the person records of the contacts. Gives a row for each record from its front matter, `organisation<TAB>id<TAB>name<TAB>domain` or `contact<TAB>id<TAB>name<TAB>organisation<TAB>emails<TAB>tier<TAB>scope tiers<TAB>keywords`. A suspended contact has `suspended` for its tier, and no scope tier and no keyword.
function emitRow() {
	if ( ! rowStarted ) { return ; }
	if ( rowSuspended ) { tierText = "suspended" ; scopeText = "" ; wordsText = "" ; }
	if ( rowKind == "organisation" ) { printf "organisation\t%s\t%s\t%s\n", rowId, rowName, rowDomain ; }
	else { printf "contact\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", rowId, ( rowName != "" ? rowName : rowId ), ( orgName != "" ? orgName : "-" ), ( mailText != "" ? mailText : "-" ), ( ownerFlag == "yes" ? "human-owner" : ( tierText != "" ? tierText : ( orgName != "" && orgName != "none" ? "tier-contact" : "-" ) ) ), ( scopeText != "" ? scopeText : "-" ), ( wordsText != "" ? wordsText : "-" ) ; }
}
FNR == 1 { emitRow() ; rowStarted = 1 ; rowSuspended = 0 ; hdrDepth = 0 ; rowId = "" ; rowName = "" ; orgName = "" ; mailText = "" ; tierText = "" ; scopeText = "" ; wordsText = "" ; rowDomain = "" ; ownerFlag = "" ; rowKind = ( index( FILENAME, orgDir ) == 1 ? "organisation" : "contact" ) ; }
/^---$/ { hdrDepth++ ; next ; }
hdrDepth != 1 { next ; }
/^contact-id: / { rowId = substr( $0, 13 ) ; }
/^organisation-id: / { rowId = substr( $0, 18 ) ; }
/^display-name: / { rowName = substr( $0, 15 ) ; }
/^organisation: / { orgName = substr( $0, 15 ) ; }
/^email: / { mailText = substr( $0, 8 ) ; }
/^is-suspended: yes$/ { rowSuspended = 1 ; }
/^tier: / { tierText = substr( $0, 7 ) ; }
/^scope-tiers: / { scopeText = substr( $0, 14 ) ; }
/^keywords: / { wordsText = substr( $0, 11 ) ; }
/^domain: / { rowDomain = substr( $0, 9 ) ; }
/^is-owner: / { ownerFlag = substr( $0, 11 ) ; }
END { emitRow() ; }
