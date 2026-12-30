## Takes with awk -F TAB -v OFS TAB the `tokens` rows (`tokens TAB <bin> TAB <runs> TAB <in> TAB <cache-read> TAB <cache-write> TAB <out>`), with -v averageOn, -v shareOn and -v cacheOn (each non-empty to switch it on);
## gives the rows with the average of each count a run when averageOn, then the cache hit percent when cacheOn, and when shareOn two percents more: the bin's share of the tokens of all four kinds in all bins, and in the bin that has the most.
{
	hitPercent[NR] = ( $4 + $5 + $6 > 0 ) ? int( ( ( $5 + 0 ) * 100 + ( $4 + $5 + $6 ) / 2 ) / ( $4 + $5 + $6 ) ) : 0
	if ( averageOn != "" ) { for ( fieldNo = 4 ; fieldNo <= 7 ; fieldNo++ ) { $fieldNo = ( $3 + 0 > 0 ) ? int( ( $fieldNo + 0 ) / ( $3 + 0 ) ) : 0 ; } ; }
	rowText[NR] = $0 ; heldAll[NR] = $4 + $5 + $6 + $7 ; totalAll += heldAll[NR] ; if ( heldAll[NR] > peakAll ) { peakAll = heldAll[NR] ; }
}
END {
	for ( rowNo = 1 ; rowNo <= NR ; rowNo++ ) {
		outLine = rowText[rowNo] ; if ( cacheOn != "" ) { outLine = outLine "\t" hitPercent[rowNo] ; }
		if ( shareOn == "" ) { print outLine ; continue ; }
		printf "%s\t%d\t%d\n", outLine, ( totalAll > 0 ) ? int( ( heldAll[rowNo] * 100 + totalAll / 2 ) / totalAll ) : 0, ( peakAll > 0 ) ? int( ( heldAll[rowNo] * 100 + peakAll / 2 ) / peakAll ) : 0
	}
}
