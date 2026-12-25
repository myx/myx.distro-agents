## Takes the rows of tokens.index, TAB-separated: day, member, routine, preset, credential, runs, in, cache-read, cache-write, out.
## Takes -v keyColumn, the column that keys the sums, and the filters -v wantSince, wantUntil, wantMember, wantRoutine, wantPreset and wantCredential, each empty for none.
## Gives `tokens <key> <runs> <in> <cache-read> <cache-write> <out>` for each key, summed over the rows that pass the filters.
( wantSince == "" || $1 >= wantSince ) && ( wantUntil == "" || ( $1 != "-" && $1 <= wantUntil ) ) && ( wantMember == "" || $2 == wantMember ) && ( wantRoutine == "" || $3 == wantRoutine ) && ( wantPreset == "" || $4 == wantPreset ) && ( wantCredential == "" || $5 == wantCredential ) {
	binKey = $keyColumn ;
	binRuns[binKey] += $6 ; binIn[binKey] += $7 ; binCacheRead[binKey] += $8 ; binCacheWrite[binKey] += $9 ; binOut[binKey] += $10 ;
}
END {
	for ( binKey in binRuns ) { printf "tokens\t%s\t%d\t%d\t%d\t%d\t%d\n", binKey, binRuns[binKey], binIn[binKey], binCacheRead[binKey], binCacheWrite[binKey], binOut[binKey] ; }
}
