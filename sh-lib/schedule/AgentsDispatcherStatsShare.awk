## Takes with awk -F TAB -v OFS TAB the `tokens` rows (`tokens TAB <bin> TAB <runs> TAB <in> TAB <cache-read> TAB <cache-write> TAB <out>`), with -v averageOn, -v shareOn and -v cacheOn (each non-empty to switch it on);
## gives the rows with the average of each count a run when averageOn, then the cache hit percent when cacheOn, and when shareOn two percents more: the bin's share of the total `in` and its share of the peak `in`.
{
	hitPercent[NR] = ( $4 + $5 + $6 > 0 ) ? int( ( ( $5 + 0 ) * 100 + ( $4 + $5 + $6 ) / 2 ) / ( $4 + $5 + $6 ) ) : 0
	if ( averageOn != "" ) { for ( fieldNo = 4 ; fieldNo <= 7 ; fieldNo++ ) { $fieldNo = ( $3 + 0 > 0 ) ? int( ( $fieldNo + 0 ) / ( $3 + 0 ) ) : 0 ; } ; }
	rowText[NR] = $0 ; heldIn[NR] = $4 + 0 ; totalIn += $4 ; if ( $4 + 0 > peakIn ) { peakIn = $4 + 0 ; }
}
END {
	for ( rowNo = 1 ; rowNo <= NR ; rowNo++ ) {
		outLine = rowText[rowNo] ; if ( cacheOn != "" ) { outLine = outLine "\t" hitPercent[rowNo] ; }
		if ( shareOn == "" ) { print outLine ; continue ; }
		printf "%s\t%d\t%d\n", outLine, ( totalIn > 0 ) ? int( ( heldIn[rowNo] * 100 + totalIn / 2 ) / totalIn ) : 0, ( peakIn > 0 ) ? int( ( heldIn[rowNo] * 100 + peakIn / 2 ) / peakIn ) : 0
	}
}
