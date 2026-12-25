#!/usr/bin/env awk

# Takes -F TAB and the scores.tsv of a wording comparison (arm in column 3, run mark in column 5). Gives one line `<runs><TAB><marked><TAB><arms with no counted run, comma-joined><TAB><capped><TAB><markup><TAB><error>`.
{
	runTotal++ ; armName = $3 ;
	if ( $5 == "-" || $5 == "cut" ) { countedArm[armName]++ ; } else { markedCount++ ; if ( $5 == "capped" ) { cappedCount++ ; } else if ( $5 == "markup" ) { markupCount++ ; } else { errorCount++ ; } ; } ;
	armSet[armName] = 1 ;
}
END {
	missingText = "" ;
	for ( armKey in armSet ) { if ( ! ( armKey in countedArm ) ) { missingText = missingText ( missingText != "" ? ", " : "" ) armKey ; } ; } ;
	printf "%d\t%d\t%s\t%d\t%d\t%d\n", runTotal, markedCount, missingText, cappedCount, markupCount, errorCount ;
}
