#!/usr/bin/awk -f
##
## AgentsManagerSessionTokens.awk -- the token figures of a session and of each of its runs, for --manager-session-read
## and --manager-session-list: ONE READING for both, so that both show one total for a session. Functions only: loaded with -f
## before the awk that calls it (AgentsManagerSessionRead.awk, AgentsManagerSessionRows.awk).
##
## The figures of an id are its store's `tokens` fact, `<in> <cache-read> <cache-write> <out>`: the running sum kept under the session id of each round (AgentsToolsSessionTokensSessionTokensAdd).
## No registry holds them. The store's owner hands the facts of every id in one walk (AgentsToolsSessionStoreSessionRunFacts), the first input of the awk that
## calls these; no file of a store is opened here.
##

## One row of the store's facts, `<id> TAB <fact> TAB <value>` (AgentsToolsSessionStoreSessionRunFacts), kept in order:
## storeFactCount[id, fact] values, each in storeFactValue[id, fact, n]. The value is the rest of
## the row, TABs and all.
function storeFactTake(rowText,    firstAt, secondAt, factId, factName) {
	firstAt = index(rowText, "\t") ; if (firstAt < 2) return ;
	factId = substr(rowText, 1, firstAt - 1) ;
	rowText = substr(rowText, firstAt + 1) ;
	secondAt = index(rowText, "\t") ; if (secondAt < 2) return ;
	factName = substr(rowText, 1, secondAt - 1) ;
	storeFactValue[factId, factName, ++storeFactCount[factId, factName]] = substr(rowText, secondAt + 1) ;
}

## The first value of one fact of an id, empty where its store keeps none.
function storeFact(factId, factName) {
	return ( ( ( factId, factName ) in storeFactCount ) ? storeFactValue[factId, factName, 1] : "" ) ;
}

## Whether the store of that id keeps that fact at all, an empty file one of them.
function storeFactSeen(factId, factName) {
	return ( ( factId, factName ) in storeFactCount ) ;
}

## The four figures of one id, a run's or a session's, into tokenWords[1..4], each as the `store` row of the read
## prints it: a number, or `-` for one that is no number; all four `-` where the store has
## no such fact, or its line holds fewer than four words. Returns 1 where all four are
## numbers: only such a run is taken into a total, and any other is a run whose figures are
## not known.
function tokensOfRun(spawnId, tokenWords,    tokenText, tokenAt, tokenKnown) {
	tokenText = storeFact(spawnId, "tokens") ;
	if (split(tokenText, tokenWords, " ") < 4) { for (tokenAt = 1 ; tokenAt <= 4 ; tokenAt++) tokenWords[tokenAt] = "-" ; }
	tokenKnown = 1 ;
	for (tokenAt = 1 ; tokenAt <= 4 ; tokenAt++) { if (tokenWords[tokenAt] !~ /^[0-9]+$/) { tokenWords[tokenAt] = "-" ; tokenKnown = 0 ; } ; }
	return tokenKnown ;
}

## One run's figures into the sum of its session, kept under a key: the figures of the session's id and of the run's id, each id
## once a key, into tokensIdSum[key, 1..4], and tokensIdSummed[key] once any of them is known. Returns 1 where the run is known:
## by its own id, or, where its own id keeps no `tokens` fact, by the session's id, under which its rounds are then kept.
function tokensTakeRun(sumKey, spawnId, sessionId,    takeAt, takeId, takeWords, wordAt) {
	for (takeAt = 1 ; takeAt <= 2 ; takeAt++) {
		takeId = ( takeAt == 1 ? sessionId : spawnId ) ;
		if (takeId == "" || takeId == "-" || ( ( sumKey, takeId ) in tokensIdTaken )) continue ;
		tokensIdTaken[sumKey, takeId] = tokensOfRun(takeId, takeWords) ;
		if (!tokensIdTaken[sumKey, takeId]) continue ;
		tokensIdSummed[sumKey] = 1 ;
		for (wordAt = 1 ; wordAt <= 4 ; wordAt++) tokensIdSum[sumKey, wordAt] += takeWords[wordAt] ;
	}
	return ( tokensIdTaken[sumKey, spawnId] || ( !storeFactSeen(spawnId, "tokens") && tokensIdTaken[sumKey, sessionId] ) ) ;
}

## A sum of figures as it is printed: a whole number, however large.
function tokensFigure(sumValue) {
	return sprintf("%.0f", sumValue) ;
}
