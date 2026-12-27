#!/usr/bin/env awk

## Takes -v storeRoot (the spawned folder) the ids, one a line on stdin, then the spawned-sessions
## registry as the file operand. Gives `<id><TAB><path>` for each wanted id whose record the
## registry names, once, in the ids' first-sight order: the record in the id's own folder first,
## else the first matching registry row in its order.
FNR == NR {
	if ( $0 != "" && !( $0 in wantedId ) ) {
		wantedId[$0] = 1 ;
		wantedOrder[++wantedCount] = $0 ;
	}
	next ;
}
{
	if ( NF < 8 ) { next ; }
	trackingId = $1 ;
	if ( trackingId == "" || trackingId ~ /^-/ || trackingId ~ /[^A-Za-z0-9._-]/ ) { next ; }
	spawnId = $8 ;
	if ( spawnId != "" && spawnId != "-" && spawnId in wantedId ) {
		offerRecord(spawnId, storeRoot "/" trackingId "/" spawnId ".spawn.md") ;
	}
	sessionId = $2 ;
	if ( sessionId != "" && sessionId != "-" && sessionId != spawnId && sessionId in wantedId ) {
		offerRecord(sessionId, storeRoot "/" trackingId "/" sessionId ".spawn.md") ;
	}
}
function offerRecord(idText, pathText,    probeLine) {
	if ( pathText in probedPath ) {
		if ( probedPath[pathText] && !( ( idText SUBSEP pathText ) in seenCandidate ) ) {
			seenCandidate[idText SUBSEP pathText] = 1 ;
			candidatePath[idText, ++candidateCount[idText]] = pathText ;
		}
		return ;
	}
	if ( ( getline probeLine < pathText ) < 0 ) {
		probedPath[pathText] = 0 ;
		close(pathText) ;
		return ;
	}
	close(pathText) ;
	probedPath[pathText] = 1 ;
	seenCandidate[idText SUBSEP pathText] = 1 ;
	candidatePath[idText, ++candidateCount[idText]] = pathText ;
}
END {
	for ( wantedAt = 1 ; wantedAt <= wantedCount ; wantedAt++ ) {
		wanted = wantedOrder[wantedAt] ;
		if ( !( wanted in candidateCount ) ) { continue ; }
		ownPath = storeRoot "/" wanted "/" wanted ".spawn.md" ;
		chosen = "" ;
		for ( candidateAt = 1 ; candidateAt <= candidateCount[wanted] ; candidateAt++ ) {
			pathText = candidatePath[wanted, candidateAt] ;
			if ( pathText == ownPath ) { chosen = pathText ; break ; }
			if ( chosen == "" ) { chosen = pathText ; }
		}
		if ( chosen != "" ) { print wanted "\t" chosen ; }
	}
}
