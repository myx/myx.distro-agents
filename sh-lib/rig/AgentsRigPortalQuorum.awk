## AgentsRigPortalQuorum.awk -- the answers of a request as AgentsToolsContactsTiersTierClosing takes them. Reads the rows of `--contact-holders` and `answerList`, `<contact>=<answer>` by blanks, in the order they came.
## Prints how many hold, and each answer of one who holds, an owner marked `<contact>@tier-owner=<answer>`. An answer of anybody else counts for nothing.
BEGIN { FS = "\t" ; }
{ holderTier[ substr( $1, 9 ) ] = $2 ; }
END {
	print NR ;
	answerCount = split( answerList, answerRows, " " ) ;
	for ( answerAt = 1 ; answerAt <= answerCount ; answerAt++ ) {
		split( answerRows[ answerAt ], answerParts, "=" ) ;
		if ( answerParts[ 1 ] in holderTier ) print answerParts[ 1 ] ( holderTier[ answerParts[ 1 ] ] == "tier-owner" ? "@tier-owner" : "" ) "=" answerParts[ 2 ] ;
	}
}
