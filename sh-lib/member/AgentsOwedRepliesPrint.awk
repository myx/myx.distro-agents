#!/usr/bin/env awk

# The owed block of one Wait result (AgentsTools.OwedReplies.decl.include): the store as the file argument, and the block printed
# from it. Loaded with -f beside AgentsOwedRepliesRule.awk, never run alone, with -v now= after= maxRows= owner= convs=
# member= memberId= dismissedFile=.
#
# A row is listed only where it addresses the member by the one rule, only where its conversation is one the Wait reads, and
# never where the member dismissed it. The human-owner's replies come first, newest first in each group, at most maxRows of
# them, then one line counting the rows left out.

function readHere( address,   conv ) {
	if ( index( convs, " * " ) ) { return 1 ; }
	conv = address ; sub( /^slack:/, "", conv ) ; sub( /:.*$/, "", conv ) ;
	if ( index( convs, " " conv " " ) ) { return 1 ; }
	return ( conv ~ /^D/ && index( convs, " D " ) ) ;
}

BEGIN {
	if ( dismissedFile == "" ) { dismissedFile = "/nonexistent" ; }
	while ( ( getline dismissedLine < dismissedFile ) > 0 ) {
		split( dismissedLine, dismissedField, "\t" ) ;
		if ( dismissedField[2] != "" ) { dismissed[dismissedField[2]] = 1 ; }
	}
	close( dismissedFile )
}

{
	if ( NF < 3 || $2 == "" || ( now - $1 ) < after || !readHere( $2 ) || ( $2 in dismissed ) || !owedAddressed( $2, $4, $5 ) ) { next ; }
	rowCount++ ;
	rowEpoch[rowCount] = $1 + 0 ;
	rowOwner[rowCount] = ( owner != "" && $3 == owner ) ;
	rowText[rowCount] = sprintf( "- %dm %s %s: %s\n", ( now - $1 ) / 60, $2, $3, $4 ) ;
}

END {
	if ( !rowCount ) { exit ; }
	printf "OWED REPLIES: %d, each answered in its own thread, at the address shown; a send elsewhere does not close it\n", rowCount ;
	for ( ownerGroup = 1 ; ownerGroup >= 0 ; ownerGroup-- ) {
		while ( shownCount < maxRows ) {
			bestRow = 0 ;
			for ( rowNo = 1 ; rowNo <= rowCount ; rowNo++ ) { if ( !rowUsed[rowNo] && rowOwner[rowNo] == ownerGroup && ( !bestRow || rowEpoch[rowNo] >= rowEpoch[bestRow] ) ) { bestRow = rowNo ; } }
			if ( !bestRow ) { break ; }
			rowUsed[bestRow] = 1 ; shownCount++ ; printf "%s", rowText[bestRow] ;
		}
	}
	if ( rowCount > shownCount ) { printf "(%d more owed replies not shown)\n", rowCount - shownCount ; }
}
