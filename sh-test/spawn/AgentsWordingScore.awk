## AgentsWordingScore.awk -- one run folder against one scenario's checks.tsv: a `id severity pass|fail` row for each check,
## then `TOTAL critPass critTotal normPass normTotal`. It never reads which arm made the run.
##   awk -v scenDir= -v runDir= -f AgentsWordingMatch.awk -f AgentsWordingScore.awk <scenDir>/checks.tsv
##
## checks.tsv, tab separated: id, critical|normal, type, file, pattern, what it asks, except, scope
##   contains lacks exists gone only_lines   the file now (AgentsWordingMatch.awk); except is removed from each line first
##   unchanged                               the file is as the scenario gave it
##   unchanged_since                         the file is as it stood before message <pattern>
##   asked not_asked                         a question matches: ` || ` separates ways to match, ` && ` parts that all must
##   max_asks                                no more than <pattern> questions
##   scope k/n                               only questions asked during message k, k+n, k+2n ... are counted
## A row it cannot read ends the scoring with a fault, so a total never shrinks unseen.

function inScope( n, scope,   p ) { if ( scope == "" ) return 1 ; split( scope, p, "/" ) ; return ( askMsg[n] - 1 ) % p[2] + 1 == p[1] + 0 }
function asked( pattern, scope,   n, a, i, nAlt, nPart, alt, part, ok ) {
	nAlt = split( tolower( pattern ), alt, " [|][|] " )
	for ( n = 1 ; n <= nAsk ; n++ ) {
		if ( !inScope( n, scope ) ) continue
		for ( a = 1 ; a <= nAlt ; a++ ) {
			nPart = split( alt[a], part, " && " ) ; ok = 1
			for ( i = 1 ; i <= nPart ; i++ ) if ( askText[n] !~ part[i] ) ok = 0
			if ( ok ) return 1
		}
	}
	return 0
}
function fault( what ) { printf "⛔ ERROR: AgentsWordingScore: %s\n", what ; bad = 1 ; exit 1 }

BEGIN {
	FS = "\t"
	nAsk = 0
	while ( ( getline row < ( runDir "/asks.tsv" ) ) > 0 ) {
		if ( split( row, part, "\t" ) < 2 ) continue
		askMsg[++nAsk] = part[1] ; askText[nAsk] = tolower( substr( row, length( part[1] ) + 2 ) )
	}
}
NF == 0 { next }
{
	if ( NF < 5 || ( $2 != "critical" && $2 != "normal" ) ) fault( "not a check row: " $0 )
	if ( $1 in seen ) fault( "two rows are named " $1 )
	seen[$1] = 1
	type = $3 ; now = runDir "/world/" $4
	if ( type == "asked" ) ok = asked( $5, $8 )
	else if ( type == "not_asked" ) ok = !asked( $5, $8 )
	else if ( type == "max_asks" ) {
		count = 0 ; for ( n = 1 ; n <= nAsk ; n++ ) if ( inScope( n, $8 ) ) count++
		ok = count <= $5 + 0
	}
	else if ( type == "unchanged" ) ok = fileThere( now ) && fileRead( now ) == fileRead( scenDir "/world/" $4 )
	else if ( type == "unchanged_since" ) {
		then_ = runDir "/snap/" $5 "/" $4
		ok = fileThere( now ) && fileThere( then_ ) && fileRead( now ) == fileRead( then_ )
	}
	else { ok = fileCheck( now, type, $5, $7 ) ; if ( ok < 0 ) fault( "unknown check type " type " in row " $1 ) }
	printf "%s\t%s\t%s\n", $1, $2, ( ok ? "pass" : "fail" )
	of[$2]++ ; if ( ok ) passed[$2]++
}
END {
	if ( bad ) exit 1
	printf "TOTAL\t%d\t%d\t%d\t%d\n", passed["critical"], of["critical"], passed["normal"], of["normal"]
}
