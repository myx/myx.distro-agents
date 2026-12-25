## Takes record files of contacts/rig-clients, as many as given, and two optional values in the environment:
## RCL_VALUE, a client id or a fingerprint, and RCL_CONTACT, a contact id; each one set keeps only the records it names.
## Gives one row a kept record, in file order: rig-client, client id, contact id, state, fingerprint, workspace label, TAB-separated.
## A record is read from its front matter, the lines between the first two `---` lines.
function flushRecord() {
	if ( clientId != "" && ( wantValue == "" || clientId == wantValue || clientFingerprint == wantValue ) && ( wantContact == "" || contactId == wantContact ) ) {
		printf "rig-client\t%s\t%s\t%s\t%s\t%s\n", clientId, contactId, clientState, clientFingerprint, clientWorkspace ;
	}
	clientId = "" ; contactId = "" ; clientState = "" ; clientFingerprint = "" ; clientWorkspace = "" ;
}
BEGIN { wantValue = ENVIRON["RCL_VALUE"] ; wantContact = ENVIRON["RCL_CONTACT"] ; }
FNR == 1 { flushRecord() ; frontCount = 0 ; }
$0 == "---" { frontCount++ ; next ; }
frontCount != 1 { next ; }
/^client-id: / { clientId = substr($0, 12) ; next ; }
/^contact-id: / { contactId = substr($0, 13) ; next ; }
/^state: / { clientState = substr($0, 8) ; next ; }
/^fingerprint: / { clientFingerprint = substr($0, 14) ; next ; }
/^workspace: / { clientWorkspace = substr($0, 12) ; next ; }
END { flushRecord() ; }
