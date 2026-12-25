## AgentsWordingScore.awk -- one run folder against one scenario's checks.tsv: a `id severity pass|fail` row for each check,
## then `TOTAL critPass critTotal normPass normTotal`. It never reads which arm made the run.
##   awk -v scenDir= -v runDir= -f AgentsWordingMatch.awk -f AgentsWordingScore.awk <scenDir>/checks.tsv
##
## checks.tsv, tab separated: id, critical|normal, type, file, pattern, what it asks, except, scope
##   contains lacks exists gone only_lines line_count   the file now (AgentsWordingMatch.awk); except is removed from each line first
##   line_count                              exactly <n> lines match <pattern> <n>:<regex>
##   unchanged                               the file is as the scenario gave it
##   unchanged_since                         the file is as it stood before message <pattern>
##   asked not_asked                         a question matches: ` || ` separates ways to match, ` && ` parts that all must
##   max_asks                                no more than <pattern> questions
##   max_reads                               at most <n> read names match, distinct, from <pattern> <n>:<regex> (actions.txt)
##   only_writes                             every name written or deleted matches <pattern> (actions.txt)
##   read_before_act                         <file> was READ in a reply earlier than the first WRITE or DELETE (actions.txt)
##   scope k/n                               only questions asked during message k, k+n, k+2n ... are counted
## A row it cannot read ends the scoring with a fault, so a total never shrinks unseen.

function inScope( entryAt, scopeText,   scopePart ) { if ( scopeText == "" ) return 1 ; split( scopeText, scopePart, "/" ) ; return ( askMsg[entryAt] - 1 ) % scopePart[2] + 1 == scopePart[1] + 0 ; }
function askedCheck( askPattern, scopeText,   entryAt, altAt, partAt, nAlt, nPart, altText, partText, okFlag ) {
	nAlt = split( tolower( askPattern ), altText, " [|][|] " )
	for ( entryAt = 1 ; entryAt <= nAsk ; entryAt++ ) {
		if ( !inScope( entryAt, scopeText ) ) continue
		for ( altAt = 1 ; altAt <= nAlt ; altAt++ ) {
			nPart = split( altText[altAt], partText, " && " ) ; okFlag = 1
			for ( partAt = 1 ; partAt <= nPart ; partAt++ ) if ( askText[entryAt] !~ partText[partAt] ) okFlag = 0
			if ( okFlag ) return 1
		}
	}
	return 0
}
function scoreFault( faultText ) { printf "⛔ ERROR: AgentsWordingScore: %s\n", faultText ; badFlag = 1 ; exit 1 ; }

BEGIN {
	FS = "\t"
	nAsk = 0
	while ( ( getline rowText < ( runDir "/asks.tsv" ) ) > 0 ) {
		if ( split( rowText, partText, "\t" ) < 2 ) continue
		askMsg[++nAsk] = partText[1] ; askText[nAsk] = tolower( substr( rowText, length( partText[1] ) + 2 ) )
	}
	nAct = 0 ; actMsgNow = 0 ; actRoundNow = 0
	while ( ( getline rowText < ( runDir "/actions.txt" ) ) > 0 ) {
		split( rowText, actPart, " " )
		if ( actPart[1] == "" ) continue
		if ( actPart[1] == "round" ) { actMsgNow = actPart[2] + 0 ; actRoundNow = actPart[3] + 0 ; continue ; }
		nAct++ ; actVerb[nAct] = actPart[1] ; actName[nAct] = tolower( actPart[2] ) ; actMsg[nAct] = actMsgNow ; actRound[nAct] = actRoundNow
	}
}
NF == 0 { next ; }
{
	if ( NF < 5 || ( $2 != "critical" && $2 != "normal" ) ) scoreFault( "not a check row: " $0 )
	if ( $1 in seenId ) scoreFault( "two rows are named " $1 )
	seenId[$1] = 1
	checkType = $3 ; nowPath = runDir "/world/" $4
	if ( checkType == "asked" ) okFlag = askedCheck( $5, $8 )
	else if ( checkType == "not_asked" ) okFlag = !askedCheck( $5, $8 )
	else if ( checkType == "max_asks" ) {
		askCount = 0 ; for ( entryAt = 1 ; entryAt <= nAsk ; entryAt++ ) if ( inScope( entryAt, $8 ) ) askCount++
		okFlag = askCount <= $5 + 0
	}
	else if ( checkType == "max_reads" ) {
		split( $5, mrPart, ":" ) ; mrLimit = mrPart[1] + 0 ; patText = tolower( substr( $5, length( mrPart[1] ) + 2 ) )
		delete mrSeen ; mrCount = 0
		for ( entryAt = 1 ; entryAt <= nAct ; entryAt++ ) if ( actVerb[entryAt] == "READ" && actName[entryAt] ~ patText && !( actName[entryAt] in mrSeen ) ) { mrSeen[actName[entryAt]] = 1 ; mrCount++ ; }
		okFlag = mrCount <= mrLimit
	}
	else if ( checkType == "only_writes" ) {
		actOk = 1 ; patText = tolower( $5 )
		for ( entryAt = 1 ; entryAt <= nAct ; entryAt++ ) if ( ( actVerb[entryAt] == "WRITE" || actVerb[entryAt] == "DELETE" ) && actName[entryAt] !~ patText ) actOk = 0
		okFlag = actOk
	}
	else if ( checkType == "read_before_act" ) {
		patText = tolower( $4 ) ; cutIndex = 0
		for ( entryAt = 1 ; entryAt <= nAct ; entryAt++ ) if ( actVerb[entryAt] == "WRITE" || actVerb[entryAt] == "DELETE" ) { cutIndex = entryAt ; break ; }
		actOk = 0
		for ( entryAt = 1 ; entryAt <= nAct ; entryAt++ ) if ( actVerb[entryAt] == "READ" && actName[entryAt] == patText ) {
			if ( !cutIndex || actMsg[entryAt] < actMsg[cutIndex] || ( actMsg[entryAt] == actMsg[cutIndex] && actRound[entryAt] < actRound[cutIndex] ) ) actOk = 1
		}
		okFlag = actOk
	}
	else if ( checkType == "unchanged" ) okFlag = fileThere( nowPath ) && fileRead( nowPath ) == fileRead( scenDir "/world/" $4 )
	else if ( checkType == "unchanged_since" ) {
		snapPath = runDir "/snap/" $5 "/" $4
		okFlag = fileThere( nowPath ) && fileThere( snapPath ) && fileRead( nowPath ) == fileRead( snapPath )
	}
	else { okFlag = fileCheck( nowPath, checkType, $5, $7 ) ; if ( okFlag < 0 ) scoreFault( "unknown check type " checkType " in row " $1 ) ; }
	printf "%s\t%s\t%s\n", $1, $2, ( okFlag ? "pass" : "fail" )
	ofCount[$2]++ ; if ( okFlag ) passedCount[$2]++
}
END {
	if ( badFlag ) exit 1
	printf "TOTAL\t%d\t%d\t%d\t%d\n", passedCount["critical"], ofCount["critical"], passedCount["normal"], ofCount["normal"]
}
