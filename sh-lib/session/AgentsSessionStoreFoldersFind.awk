## Takes the spawned-sessions registry, AGENTS_SESSION_STORE_ROOT and the optional AGENTS_SESSION_STORE_LEAF; prints each
## session folder path named by field 2 then field 8 of a row, once each, when it holds the leaf (if one is named).
BEGIN {
	storeBase = ENVIRON["AGENTS_SESSION_STORE_ROOT"] ;
	leafName = ENVIRON["AGENTS_SESSION_STORE_LEAF"] ;
}
NF {
	prevName = "" ;
	for ( fieldAt = 2 ; fieldAt <= 8 ; fieldAt += 6 ) {
		candidateName = $fieldAt ;
		if ( candidateName == "" || candidateName == "-" || candidateName == prevName ) continue ;
		prevName = candidateName ;
		folderPath = storeBase "/" candidateName ;
		if ( leafName != "" ) {
			leafPath = folderPath "/" leafName ;
			if ( ( getline probeLine < leafPath ) < 0 ) continue ;
			close(leafPath) ;
		}
		print folderPath ;
	}
}
