## Takes the session ids, a line each, -v factsWanted (the facts asked for, spaces apart) and ENVIRON["MDAT_SESSION_FACTS_STORE"] (the folder of the session stores);
## gives `<id> TAB <fact> TAB <value>` for each fact of a named file of the store of each id: the first line of a file, the last milestone, the sources of the wait,
## the marks, the log path and the transcript path.
## the first line, or a newline where there is no file to read, which no line can be
function firstOf(filePath,    lineText, readRc) {
	lineText = "" ; readRc = ( getline lineText < filePath ) ; close(filePath) ;
	return ( readRc > 0 ? lineText : ( readRc < 0 ? "\n" : "" ) ) ;
}
BEGIN {
	OFS = "\t" ; storeRoot = ENVIRON["MDAT_SESSION_FACTS_STORE"] ;
	wantTotal = split(factsWanted, wantNames, " ") ;
	for (wantAt = 1 ; wantAt <= wantTotal ; wantAt++) wantedFact[wantNames[wantAt]] = 1 ;
	lineTotal = split("tokens usage-limit chapter model activity", lineNames, " ") ;
	markTotal = split("dismissed dismissed.handback ended review-expired", markNames, " ") ;
}
$1 == "" || $1 == "-" || $1 == "." || $1 == ".." || index($1, "/") > 0 || ( $1 in factIdSeen ) { next ; }
{
	factIdSeen[$1] = 1 ; storeDir = storeRoot "/" $1 ;
	for (lineAt = 1 ; lineAt <= lineTotal ; lineAt++) {
		if (!( lineNames[lineAt] in wantedFact )) continue ;
		factText = firstOf(storeDir "/" lineNames[lineAt]) ;
		if (factText != "" && factText != "\n") print $1, lineNames[lineAt], factText ;
	}
	if ("milestone" in wantedFact) {
		factText = "" ;
		while (( getline lineText < ( storeDir "/milestones" ) ) > 0) { if (lineText != "") factText = lineText ; }
		close(storeDir "/milestones") ;
		if (factText != "") print $1, "milestone", factText ;
	}
	if ("wait" in wantedFact) {
		while (( getline lineText < ( storeDir "/wait/state" ) ) > 0) {
			if (index(lineText, "sources:") == 1) { print $1, "wait", substr(lineText, 9) ; break ; }
		}
		close(storeDir "/wait/state") ;
	}
	if ("mark" in wantedFact) {
		for (markAt = 1 ; markAt <= markTotal ; markAt++) {
			factText = firstOf(storeDir "/" markNames[markAt]) ;
			if (factText != "\n") print $1, "mark:" markNames[markAt], factText ;
		}
	}
	if ("log" in wantedFact) { if (firstOf(storeDir "/session.log") != "\n") print $1, "log", storeDir "/session.log" ; }
	if ("transcript" in wantedFact) {
		factText = firstOf(storeDir "/transcript") ;
		if (factText != "" && factText != "\n") { if (firstOf(factText) != "\n") print $1, "transcript", factText ; }
	}
}
