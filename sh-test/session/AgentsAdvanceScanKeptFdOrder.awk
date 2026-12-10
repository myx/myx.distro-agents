## For AgentsAdvanceInputScanStatesCheck: the launch lines that keep fd 4 before they redirect stderr.
## Takes: siteMark, then the include. Gives: "<launch lines> <of them with 4>&2 ahead of 2>& or 2>>>".
index($0, siteMark) {
	siteCount++
	keptAt = index($0, "4>&2")
	dupAt = index($0, "2>&")
	appendAt = index($0, "2>>")
	redirectAt = dupAt
	if ( redirectAt == 0 || ( appendAt > 0 && appendAt < redirectAt ) ) { redirectAt = appendAt ; }
	if ( keptAt > 0 && redirectAt > 0 && keptAt < redirectAt ) { orderedCount++ ; }
}
END { printf "%d %d", siteCount, orderedCount ; }
