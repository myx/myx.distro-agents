#!/usr/bin/env awk
## Takes -v budgetBytes, capBytes, absentText, presentText and an xtrace of one call.
## Prints the bytes of the files the call sourced, once each, whether the total is in budget, the files past the cap, and how many named files it did and did not parse.
/^[+]+ (\.|source) / {
	pathName = $0 ; sub(/^[+]+ (\.|source) /, "", pathName) ; gsub(/"/, "", pathName) ;
	sub(/^[ \t]+/, "", pathName) ; sub(/[ \t]+$/, "", pathName) ;
	if ( pathName == "" || (pathName in seenName) ) { next ; }
	seenName[pathName] = 1 ;
	sizeBytes = 0 ;
	while ( (getline recText < pathName) > 0 ) { sizeBytes += length(recText) + 1 ; }
	close(pathName) ;
	fileName = pathName ; sub(/^.*\//, "", fileName) ;
	seenFile[fileName] = 1 ;
	totalBytes += sizeBytes ;
	if ( sizeBytes > capBytes ) { overText = overText " " fileName ; }
}
END {
	printf "bytes=%d", totalBytes ;
	printf " budget=%s", ( totalBytes <= budgetBytes ? "kept" : "over" ) ;
	printf " over-cap=%d%s", split(overText, tmpList, " "), overText ;
	hitCount = 0 ; split(absentText, wantList, " ") ; for ( wantKey in wantList ) { if ( wantList[wantKey] != "" && (wantList[wantKey] in seenFile) ) { hitCount++ ; } ; }
	printf " parsed-what-it-should-not=%d", hitCount ;
	hitCount = 0 ; split(presentText, wantList, " ") ; for ( wantKey in wantList ) { if ( wantList[wantKey] == "" || (wantList[wantKey] in seenFile) ) { hitCount++ ; } ; }
	printf " parsed-what-it-must=%d", hitCount ;
}
