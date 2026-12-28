#!/usr/bin/awk -f
##
## AgentsManagerSessionRows.awk -- the rows of --manager-session-list: the measured rows of
## the spawned-sessions registry grouped into coworking sessions, each session with its
## runs, and one row of counters. Called by AgentsTools.ManagerSession.exec.include with three
## inputs, in this order: the store's facts of the runs and sessions given (AgentsToolsSessionStoreSessionRunFacts
## tokens usage-limit chapter), the pending-replies registry file, then the measured rows
## (measuredDated of AgentsToolsRegistryMeasureRows: eleven stored columns, live, state,
## started-at, resolved-at, session-comment, session-state, session-state-at). -v activeOnly=1
## keeps the sessions whose phase, the last field of their row, is `active` or `ended` (a session that ended inside the last minute;
## a finished or a failed one alike, S7.29). -v loadAverage is
## the figure of the counters row, and
## -v hostName the name of this host, which stands last in that row, `-` where none is given. In
## the environment, MDAT_MANAGER_CONTROL is a line `<session-id> <alive|gone> <pid>` for
## each session whose control thread left a pid file or a lock, as it was measured for this
## call (AgentsToolsManagerSessionRowsControls): a session with no line there has none. The
## tokens of each run are taken from the store's facts, by the one reading the read of a
## session has too (tokensTakeRun, AgentsManagerSessionTokens.awk, loaded with -f before this file),
## and so are the usage-limit flag of a run and the chapter of a session. The
## minutes of a date are dateMinutes of AgentsManagerDateMinutes.awk, loaded with -f before this file too.
##
## A session is the rows that carry one session-id; a row with none (an empty sandbox, a
## record with no header) is a session of its own under its tracking name. Nothing here
## measures: live and state are the row's own, as the render derives them, and the state of a
## session is nothing but those states, added up (the END block). A row that is
## not sixteen, eighteen or nineteen words, a sandbox folder named with a space, cannot be
## read and is left out; one of sixteen is a row of a caller that counts no state of a
## session, and reads `-` there; one of nineteen carries the refused count too.
## The state its control thread stored for a session stands at the end of its row beside the
## state derived here, each as it is: where the two differ, neither is changed. With MDAT_MANAGER_SESSIONS
## naming the sessions root, a rendered session's stored state and date come from the kept state index:
## its prefix parts in MDAT_MANAGER_STATE_INDEX_DIR, or the legacy file MDAT_MANAGER_STATE_INDEX. A
## missing prefix part falls back to that session's control/state, as a missing index does.
## THE TOKENS OF A SESSION are the last field but one of its row, one number: the four figures,
## in, cache read, cache write and out, of the session's own id and of each of its runs' ids, each id once, all added. A run whose figures
## are not known is left out, and the number then ends with `+`: it is not the whole. `-` where
## no id of the session has known figures. A spawn id that two records carry is one run.
## THE USAGE-LIMIT FLAG of a session, the third-last field of its row, is the one wording
## the run's own store keeps when the provider refused it for its API usage limit -- that it
## stopped on the provider usage limit and the date it reopens (usageLimitOfRun, one more
## small file of a run's store), `-` where no run of the session was refused. The last of its
## refused runs wins, since a later refusal is the one that still holds.
## THE REFUSED COUNT of a session, the second-last field of its row, is every one of its runs' own
## `refused` count added: not only the refusal that stopped a run, every one a
## run's harness loop hit. `-` where none of the session's runs ever carried one.
## THE CHAPTER of a session, the last field but one of its row, is the one line its executor set with --set-session-chapter, read
## from the session's store; `-` where there is none, or where the row is no session of its own.
## THE PHASE of a session, the last field of its row, is the one rule of an active session for every door, the CLI's
## --active and the console's lists alike: `active` (activeState), `ended` (recentlyEnded), else `closed`.
##
## Every line goes out behind five sort keys and a TAB each, for
## `sort -t <TAB> -k1,1nr -k2,2n -k3,3n -k4,4n -k5,5n` and a cut of them: the session's
## start in minutes (-1 with no date, so last), its place in the registry, 0 for the
## session row and 1 for a run, the run's start in minutes, the run's place. The counters
## row carries -2, so it is the last line.
##

## Whether a session of that state is active: one that is not finished, and with which
## something can still be done from this host. `running`, and `busy`, every live run of it waiting on a busy provider. `ready`: every live run of it is waiting in Wait for input. `waiting`: no live process and a run
## of it waiting on an answer, which can be answered or dismissed, or every live run of it in a
## wait on a person, which is what it is doing. `unclosed`, no live process
## and a record still open: the record can be closed, the run started again. `awaiting-review`, every run of it ended or handed back and one
## parked: its handback waits for a verdict. Not `finished`, and not `failed`, every run of it died on its start: a failed session is ended;
## and not `unknown-foreign`, which is another host's: nothing can be done with it from here. `starting`, a run the main
## loop is still starting (its start marker has no result yet), whose process is not seen yet.
## A SESSION THAT ENDED IN THE LAST MINUTE STAYS IN THE ACTIVE LIST, finished or failed, so a run that dies between two
## refreshes is seen. Its row is marked as ended, with its age, and the counters leave it out.
function recentlyEnded(sessionKey) {
	if (nowMinutes == "") { nowMinutes = ENVIRON["MDAT_MANAGER_NOW_MINUTES"] ; if (nowMinutes == "") { srand() ; nowMinutes = int(srand() / 60) ; } ; }
	return ( ( sessionState[sessionKey] == "finished" || sessionState[sessionKey] == "failed" ) && sessionEnd[sessionKey] >= 0 && nowMinutes >= sessionEnd[sessionKey] && nowMinutes - sessionEnd[sessionKey] <= 1 ) ;
}

function activeState(stateWord) {
	return ( stateWord == "running" || stateWord == "busy" || stateWord == "starting" || stateWord == "waiting" || stateWord == "ready" || stateWord == "paused" || stateWord == "awaiting-review" || stateWord == "unclosed" ) ;
}

## The usage-limit flag of one run, from the store's facts: the `usage-limit` fact, the one wording
## the close keeps there when the provider refused the run because its API usage limit was reached --
## that it stopped on the provider usage limit, and the date the provider said it reopens
## (AgentsTools.UsageLimit.decl.include). Empty where the run has none. THE ACCEPT'S OWN WORDS ARE
## NO REFUSAL: a record the accept of a review settled carries the accept written here
## from its end-reason, a leftover of that writer, so it is not a flag.
function usageLimitOfRun(spawnId,    limitText) {
	limitText = storeFact(spawnId, "usage-limit") ;
	if (substr( limitText, 1, 45 ) == "stopped by a provider refusal: the accept of ") limitText = "" ;
	return limitText ;
}

## The chapter of one session, from the store's facts: the `chapter` fact that the executor sets
## (--set-session-chapter), its whitespace written as `_` as the registry writes a name; `-` where it has none.
function chapterOfSession(sessionId,    chapterText) {
	chapterText = storeFact(sessionId, "chapter") ;
	gsub(/[ \t]+/, "_", chapterText) ;
	sub(/^_+/, "", chapterText) ; sub(/_+$/, "", chapterText) ;
	return ( chapterText == "" ? "-" : chapterText ) ;
}

BEGIN {
	OFS = "\t" ;
	sessionsDir = ENVIRON["MDAT_MANAGER_SESSIONS"] ;
	stateIndexFile = ENVIRON["MDAT_MANAGER_STATE_INDEX"] ;
	stateIndexDirectory = ENVIRON["MDAT_MANAGER_STATE_INDEX_DIR"] ;
	stateIndexTotal = 0 ;
	if (stateIndexDirectory != "") {
		stateIndexDirectoryPrefix = stateIndexDirectory "/" ;
		for (stateIndexArg = 1 ; stateIndexArg < ARGC ; stateIndexArg++) {
			stateIndexPath = ARGV[stateIndexArg] ;
			if (substr(stateIndexPath, 1, length(stateIndexDirectoryPrefix)) != stateIndexDirectoryPrefix) continue ;
			stateIndexPaths[++stateIndexTotal] = stateIndexPath ;
			stateIndexPart = stateIndexPath ;
			sub(/.*\//, "", stateIndexPart) ;
			sub(/\.rows$/, "", stateIndexPart) ;
			statePartSeen[stateIndexPart] = 1 ;
			delete ARGV[stateIndexArg] ;
		}
	} else if (stateIndexFile != "") {
		stateIndexPaths[++stateIndexTotal] = stateIndexFile ;
	}
	for (stateIndexAt = 1 ; stateIndexAt <= stateIndexTotal ; stateIndexAt++) {
		stateIndexPath = stateIndexPaths[stateIndexAt] ;
		while ((getline stateIndexLine < stateIndexPath) > 0) {
			stateIndexFields = split(stateIndexLine, stateIndexField, "\t") ;
			if (stateIndexFields >= 2 && stateIndexField[2] ~ /^[a-z][a-z0-9-]*$/) {
				stateIndexWord[stateIndexField[1]] = stateIndexField[2] ;
				stateIndexDate[stateIndexField[1]] = (stateIndexField[3] == "" ? "-" : stateIndexField[3]) ;
			}
		}
		close(stateIndexPath) ;
	}
	## The states a run is in, as the registry derives them, in the order a tally names them: those of a live run first.
	## `paused` sits among the live ones: a run a pause holds is alive and held, never busy and never ended.
	stateTotal = split("thinking tool idling busy starting waiting ready paused parked unclosed failed finished", stateOrder, " ") ;
	controlTotal = split(ENVIRON["MDAT_MANAGER_CONTROL"], controlLines, "\n") ;
	for (controlAt = 1 ; controlAt <= controlTotal ; controlAt++) {
		if (split(controlLines[controlAt], controlWords, " ") >= 2) controlOf[controlWords[1]] = controlWords[2] ;
	}
}

## The store's facts of the rows' runs and sessions, then the pending-replies registry: its rows are
## key source session-id owner status blocked-on channel. Read for the counter of open asks, and for the asking id of each of them: that id is the session
## itself or the run that asked, so an ask still open is a row's own fact wherever the row
## stands, and the state of the session below counts it.
FILENAME == ARGV[1] { storeFactTake($0) ; next ; }

FILENAME == ARGV[2] {
	if ($2 == "ask" && $5 == "reply-pending") { pendingAnswers++ ; openAsker[$3] = 1 ; }
	next ;
}

NF != 16 && NF != 18 && NF != 19 { next ; }

{
	sessionKey = ( $2 == "-" ? $1 : $2 ) ;
	if (!(sessionKey in sessionPlace)) {
		sessionPlace[sessionKey] = ++sessionTotal ;
		sessionOf[sessionTotal] = sessionKey ;
		sessionName[sessionKey] = "-" ; sessionStart[sessionKey] = -1 ; sessionEnd[sessionKey] = -1 ;
		sessionStored[sessionKey] = "-" ; sessionStoredAt[sessionKey] = "-" ;
	}
	## The stored state of the session: every row of it carries the same two, and where a
	## row was read from its record after the others, the later one is the newer.
	if (( NF == 18 || NF == 19 ) && $17 != "-") { sessionStored[sessionKey] = $17 ; sessionStoredAt[sessionKey] = $18 ; }
	## A row with no session id is a session under its tracking name, which is no id of a
	## session: no control thread is its own.
	if ($2 != "-") sessionById[sessionKey] = 1 ;
	runTotal++ ;
	runSession[runTotal] = sessionKey ;
	runStart[runTotal] = $14 ; runEnd[runTotal] = $15 ;
	runActivity[runTotal] = "-" ;
	## WHAT A LIVE RUN IS DOING is the registry's own word for it, field 13: `waiting` where it sits in a call that
	## waits on a person or sits idle on its floor, `working` for `thinking` and `tool`. No file of the run's store is read for it a second time.
	if ($12 == "running") {
		sessionLive[sessionKey] = 1 ;
		sessionLiveCount[sessionKey]++ ;
		## A RUN A PAUSE HOLDS IS NEITHER WORKING NOR WAITING: it is counted apart, so the counters and the
		## session's own state say what holds it, and no reader takes it for a busy or an idle run.
		if ($13 == "paused") { runActivity[runTotal] = "paused" ; agentsPaused++ ; sessionLivePaused[sessionKey]++ ; }
		## A RUN WAITING ON A BUSY PROVIDER IS COUNTED APART TOO, and the counters row gains no column for it: that
		## row's seven fields are pinned by every console fixture, and the run's own word names the pause.
		else if ($13 == "busy") { runActivity[runTotal] = "busy" ; sessionLiveBusy[sessionKey]++ ; }
		else if ($13 == "waiting" || $13 == "idling" || $13 == "ready") { runActivity[runTotal] = "waiting" ; agentsWaiting++ ; sessionLiveWaiting[sessionKey]++ ; if ($13 == "ready") sessionLiveReady[sessionKey]++ ; }
		else { runActivity[runTotal] = "working" ; agentsWorking++ ; }
	}
	## A RUN THAT IS STILL HERE IS RUNNING, whatever its record says: a `spawn-failed` mark written before the run started
	## cannot end it. Otherwise a settled status stands, and a run that died on its start reads `failed`.
	## A run whose ending was ordered (control/closed) is finished in $13, and that stands.
	runStateWord = ( $6 == "spawn-failed" && $12 != "running" && $13 != "finished" ? "failed" : $13 ) ;
	if (runStateWord == "failed") sessionFailed[sessionKey] = 1 ;
	## A settled death and a clean advance-pass close share one status word (spawn-ended-without-close):
	## $13 already tells them apart, so this reads the derived word, never the raw status again.
	else if (runStateWord == "finished") sessionEnded[sessionKey] = 1 ;
	if ($12 == "remote" && runStateWord == "unclosed") sessionForeign[sessionKey] = 1 ;
	if ((runStateWord == "unclosed" && $12 != "remote") || runStateWord == "waiting" || runStateWord == "ready") sessionOpen[sessionKey] = 1 ;
	if (runStateWord == "parked") sessionAwaiting[sessionKey] = 1 ;
	if (runStateWord == "starting") sessionStarting[sessionKey] = 1 ;
	## AN ASK STILL WAITING IS THE SESSION'S OWN, whether its run still stands or not: it is counted by
	## the asking id its row carries, the session's own id or the id of one of its runs.
	if (($2 != "-" && ($2 in openAsker)) || ($8 != "-" && ($8 in openAsker))) sessionAsked[sessionKey] = 1 ;
	sessionRuns[sessionKey]++ ;
	## The tokens of the run, in the sum of its session with the session's own; a run with no known figures is counted apart.
	if (!( ( sessionKey, $8 ) in tokenTaken )) {
		if ($8 != "-") tokenTaken[sessionKey, $8] = 1 ;
		if (!tokensTakeRun(sessionKey, $8, $2)) sessionTokenUnknown[sessionKey]++ ;
	}
	## A run stopped on the provider's usage limit flags its session, with the date it reopens:
	## the last of its runs that says so wins, since a later refusal is the one that still holds.
	if (!( ( sessionKey, $8 ) in limitTaken )) {
		if ($8 != "-") limitTaken[sessionKey, $8] = 1 ;
		limitText = usageLimitOfRun($8) ;
		if (limitText != "" && ( !( sessionKey in sessionUsageLimit ) || limitText > sessionUsageLimit[sessionKey] )) sessionUsageLimit[sessionKey] = limitText ;
	}
	## EVERY REFUSAL IS FLAGGED, NOT ONLY THE USAGE LIMIT: the session's own total,
	## the refused count of every one of its runs added, field nineteen where the row carries
	## it, `-` where none of its runs ever were. A run with no bare id, or none refused, adds nothing.
	if (NF == 19 && $19 != "-" && $19 ~ /^[0-9]+$/) sessionRefused[sessionKey] += $19 ;
	sessionStates[sessionKey, runStateWord]++ ;
	if (sessionName[sessionKey] == "-") sessionName[sessionKey] = $16 ;
	runMinutes[runTotal] = dateMinutes(runStart[runTotal]) ;
	if (runMinutes[runTotal] >= 0 && (sessionStart[sessionKey] < 0 || runMinutes[runTotal] < sessionStart[sessionKey])) {
		sessionStart[sessionKey] = runMinutes[runTotal] ; sessionStartText[sessionKey] = runStart[runTotal] ;
	}
	endMinutes = dateMinutes(runEnd[runTotal]) ;
	if (endMinutes > sessionEnd[sessionKey]) { sessionEnd[sessionKey] = endMinutes ; sessionEndText[sessionKey] = runEnd[runTotal] ; }
	runRow[runTotal] = $8 OFS $5 OFS $6 OFS $12 OFS runStateWord OFS runStart[runTotal] OFS runEnd[runTotal] OFS $4 OFS $11 ;
}

END {
	for (sessionAt = 1 ; sessionAt <= sessionTotal ; sessionAt++) {
		sessionKey = sessionOf[sessionAt] ;
		## THE STATE OF THE SESSION IS THE STATE OF ITS AGENTS AND OF ITS QUESTIONS: live runs make it running, or
		## waiting where every one of them sits in a wait on a person; with none live, waiting where a run of it waits
		## on an answer, then an open record of another host's, else one still open, else one handed back and parked, awaiting
		## its verdict, else every run of it failed on its
		## start, else finished. ALL AGENTS FINISHED MAKE THE SESSION FINISHED, NEVER WAITING: a question
		## still open does not hold a session whose runs have all ended -- it is counted in the counters row.
		if (sessionKey in sessionLive) {
			if (sessionLivePaused[sessionKey] == sessionLiveCount[sessionKey]) sessionState[sessionKey] = "paused" ;
			else if (sessionLiveBusy[sessionKey] == sessionLiveCount[sessionKey]) sessionState[sessionKey] = "busy" ;
			else if (sessionLiveReady[sessionKey] == sessionLiveCount[sessionKey]) sessionState[sessionKey] = "ready" ;
			else sessionState[sessionKey] = ( sessionLiveWaiting[sessionKey] == sessionLiveCount[sessionKey] ) ? "waiting" : "running" ;
		}
		else if (sessionKey in sessionStarting) sessionState[sessionKey] = "starting" ;
		else if ((sessionKey, "waiting") in sessionStates) sessionState[sessionKey] = "waiting" ;
		else if (sessionKey in sessionOpen && sessionKey in sessionAsked) sessionState[sessionKey] = "waiting" ;
		else if (sessionKey in sessionForeign) sessionState[sessionKey] = "unknown-foreign" ;
		else if (sessionKey in sessionOpen) sessionState[sessionKey] = "unclosed" ;
		else if (sessionKey in sessionAwaiting) sessionState[sessionKey] = "awaiting-review" ;
		else if ((sessionKey in sessionFailed) && !( sessionKey in sessionEnded )) sessionState[sessionKey] = "failed" ;
		else sessionState[sessionKey] = "finished" ;
		if (sessionState[sessionKey] == "running") sessionsRunning++ ;
		if (sessionState[sessionKey] == "paused") sessionsPaused++ ;
		sessionPhase[sessionKey] = ( activeState(sessionState[sessionKey]) ? "active" : ( recentlyEnded(sessionKey) ? "ended" : "closed" ) ) ;
		if (activeOnly && sessionPhase[sessionKey] == "closed") continue ;
		if (learnOnly && sessionState[sessionKey] != "finished") continue ;
		## A STATE WRITE MOVES NO RECORD: the stored state of a rendered session is read from the state index,
		## or from its own file when the whole index or its session's prefix part is not there.
		if ( sessionsDir != "" && ( sessionKey in sessionById ) && sessionKey !~ /[\/[:space:]]/ ) {
			if ( stateIndexFile != "" || ( stateIndexDirectory != "" && (substr(sessionKey, 1, 2) in statePartSeen) ) ) {
				sessionStored[sessionKey] = "-" ; sessionStoredAt[sessionKey] = "-" ;
				if ( sessionKey in stateIndexWord ) { sessionStored[sessionKey] = stateIndexWord[sessionKey] ; sessionStoredAt[sessionKey] = stateIndexDate[sessionKey] ; }
			} else {
				freshStatePath = sessionsDir "/" sessionKey "/control/state" ;
				freshStateWord = "" ; freshStateDate = "" ;
				while ( ( getline freshStateLine < freshStatePath ) > 0 ) {
					if ( freshStateLine ~ /^state:/ ) {
						freshStateValue = freshStateLine ;
						sub( /^state:[ \t]*/, "", freshStateValue ) ;
						gsub( /[ \t]+$/, "", freshStateValue ) ;
						gsub( /[ \t]+/, "_", freshStateValue ) ;
						if ( freshStateWord == "" && freshStateValue ~ /^[a-z][a-z0-9-]*$/ ) freshStateWord = freshStateValue ;
					} else if ( freshStateLine ~ /^state-at:/ ) {
						freshStateValue = freshStateLine ;
						sub( /^state-at:[ \t]*/, "", freshStateValue ) ;
						gsub( /[ \t]+$/, "", freshStateValue ) ;
						gsub( /[ \t]+/, "_", freshStateValue ) ;
						if ( freshStateDate == "" && freshStateValue != "" ) freshStateDate = freshStateValue ;
					}
				}
				close( freshStatePath ) ;
				if ( freshStateWord != "" ) { sessionStored[sessionKey] = freshStateWord ; sessionStoredAt[sessionKey] = ( freshStateDate == "" ? "-" : freshStateDate ) ; }
			}
		}
		stateTally = "" ;
		for (stateAt = 1 ; stateAt <= stateTotal ; stateAt++) {
			if ((sessionKey, stateOrder[stateAt]) in sessionStates) stateTally = stateTally ( stateTally == "" ? "" : "," ) stateOrder[stateAt] "=" sessionStates[sessionKey, stateOrder[stateAt]] ;
		}
		## The date of a state is on record for a session that ended alone: when its last run closed.
		## Then, at the end of the row, what its control thread stored and whether that thread lives;
		## its tokens; the usage-limit flag of its runs, `-` where none was refused; its refused count, its chapter, and, last, its phase.
		print sessionStart[sessionKey], sessionAt, 0, 0, 0, "session", sessionKey, sessionName[sessionKey], sessionState[sessionKey], ( sessionStart[sessionKey] < 0 ? "-" : sessionStartText[sessionKey] ), ( ( sessionState[sessionKey] == "finished" || sessionState[sessionKey] == "failed" ) && sessionEnd[sessionKey] >= 0 ? sessionEndText[sessionKey] : "-" ), sessionRuns[sessionKey], stateTally, sessionStored[sessionKey], sessionStoredAt[sessionKey], ( ( sessionKey in sessionById ) && ( sessionKey in controlOf ) ? controlOf[sessionKey] : "none" ), \
			( ( sessionKey in tokensIdSummed ) ? tokensFigure(tokensIdSum[sessionKey, 1] + tokensIdSum[sessionKey, 2] + tokensIdSum[sessionKey, 3] + tokensIdSum[sessionKey, 4]) ( ( sessionKey in sessionTokenUnknown ) ? "+" : "" ) : "-" ), \
			( ( sessionKey in sessionUsageLimit ) ? sessionUsageLimit[sessionKey] : "-" ), \
			( ( sessionKey in sessionRefused ) && sessionRefused[sessionKey] > 0 ? sessionRefused[sessionKey] : "-" ), \
			( ( sessionKey in sessionById ) ? chapterOfSession(sessionKey) : "-" ), sessionPhase[sessionKey] ;
	}
	for (runAt = 1 ; runAt <= runTotal ; runAt++) {
		sessionKey = runSession[runAt] ;
		if (activeOnly && sessionPhase[sessionKey] == "closed") continue ;
		if (learnOnly && sessionState[sessionKey] != "finished") continue ;
		## A run with no date stands after the dated ones of its session.
		print sessionStart[sessionKey], sessionPlace[sessionKey], 1, ( runMinutes[runAt] < 0 ? 99999999999 : runMinutes[runAt] ), runAt, "run", sessionKey, runRow[runAt], runActivity[runAt] ;
	}
	## Paused comes with the step of pause and resume: the sessions a pause holds, then the runs of them.
	print -2, 0, 0, 0, 0, "counters", sessionsRunning + 0, sessionsPaused + 0, agentsWorking + 0, agentsWaiting + 0, pendingAnswers + 0, ( loadAverage == "" ? "-" : loadAverage ), ( hostName == "" ? "-" : hostName ) ;
}
