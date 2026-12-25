#!/usr/bin/env awk

# Takes a native client log, one JSON event a line. Gives `<in> <cache-read> <cache-write> <out>`, summed over each assistant message once, by its id, at the last usage the log gives it; nothing where the log has none.
function numRead(keyName,    atPos, restText) {
	atPos = index(usageText, "\"" keyName "\":") ;
	if (atPos == 0) { return 0 ; } ;
	restText = substr(usageText, atPos + length(keyName) + 3) ;
	sub(/^ */, "", restText) ;
	return restText + 0 ;
}
index($0, "\"type\":\"assistant\"") && index($0, "\"usage\":{") {
	if (!match($0, /"id":"msg_[^"]*"/)) { next ; } ;
	msgId = substr($0, RSTART, RLENGTH) ;
	usageText = substr($0, index($0, "\"usage\":{")) ;
	if (!(msgId in seenSet)) { seenSet[msgId] = 1 ; orderList[++rowCount] = msgId ; } ;
	tokensIn[msgId] = numRead("input_tokens") ;
	tokensCacheRead[msgId] = numRead("cache_read_input_tokens") ;
	tokensCacheWrite[msgId] = numRead("cache_creation_input_tokens") ;
	tokensOut[msgId] = numRead("output_tokens") ;
}
END {
	for (rowIndex = 1 ; rowIndex <= rowCount ; rowIndex++) {
		msgKey = orderList[rowIndex] ;
		sumIn += tokensIn[msgKey] ; sumCacheRead += tokensCacheRead[msgKey] ; sumCacheWrite += tokensCacheWrite[msgKey] ; sumOut += tokensOut[msgKey] ;
	} ;
	if (rowCount > 0) { printf "%d %d %d %d\n", sumIn, sumCacheRead, sumCacheWrite, sumOut ; } ;
}
