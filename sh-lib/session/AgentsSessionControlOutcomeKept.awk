#!/usr/bin/env awk
## Takes -v keptBefore and the outcome file of a control thread, in blocks that each open with a `request: ` line. Prints the last keptBefore blocks, whole, and nothing of what stands before the first block.
/^request: / {
	blockNo++ ;
}
{
	blockOf[NR] = blockNo ;
	lineOf[NR] = $0 ;
}
END {
	for ( lineNo = 1 ; lineNo <= NR ; lineNo++ ) {
		if ( blockOf[lineNo] > 0 && blockOf[lineNo] > blockNo - keptBefore ) {
			print lineOf[lineNo] ;
		} ;
	} ;
}
