## Takes the active set's live-block rows (17 columns a row) and AGENTS_GRANTS_ACTIVE_WS; gives the session store of
## each session id and spawn id of a row, the same two store names an AgentsToolsSessionStoreSessionFoldersFind row names.
NF == 17 {
	activePrev = ""
	for ( activeField = 2 ; activeField <= 8 ; activeField += 6 ) {
		activeName = $activeField
		if ( activeName == "" || activeName == "-" || activeName == activePrev ) continue
		activePrev = activeName
		print ENVIRON["AGENTS_GRANTS_ACTIVE_WS"] "/.local/agents/sessions/" activeName
	}
}
