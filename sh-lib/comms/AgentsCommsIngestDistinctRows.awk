#!/usr/bin/env awk

# Takes event rows, tab-separated (-F). Gives each row once: a row is the same as an earlier one where its kind (field 1) and the columns that name it agree. The first copy wins.
NF {
	if ( $1 == "rx" || $1 == "rx-" || $1 == "att" ) { keyText = $1 "\036" $2 "\036" $3 "\036" $6 ; }
	else if ( $1 == "fl" ) { keyText = $1 "\036" $2 "\036" $4 ; }
	else if ( $1 == "thr" ) { keyText = $1 "\036" $2 ; }
	else { keyText = $1 "\036" $2 "\036" $3 ; } ;
	if ( keyText in seenSet ) { next ; } ;
	seenSet[keyText] = 1 ; print ;
}
