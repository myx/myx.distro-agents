#!/usr/bin/env awk

# Takes -F TAB, -v limitCount, -v opText and `git log` rows `<date><TAB><author><TAB><hash><TAB><subject>`. Gives the first limitCount rows with the subject cut to 200 characters, then a line saying so where more rows exist.
NF < 4 { next ; }
NR > limitCount { moreFlag = 1 ; next ; }
{
	subjectText = $4 ;
	for ( fieldIndex = 5 ; fieldIndex <= NF ; fieldIndex++ ) { subjectText = subjectText "\t" $fieldIndex ; } ;
	printf "%s\t%s\t%s\t%s\n", $1, $2, $3, substr( subjectText, 1, 200 ) ;
}
END { if ( moreFlag ) { printf "# %s: output limited to %d commits, more exist -- narrow with --since/--until or a path\n", opText, limitCount ; } ; }
