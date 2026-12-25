## Takes with awk -F TAB the scan's record table (`<sandbox> <name> <written epoch> <spawn-id> <session-id> <owner> <status> ...`), with -v nowEpoch; gives `<session> <owner> <failed starts> <minutes since the newest> <its spawn-id>` a line
## for each session whose starts failed twice or more within the hour and that has no run open.
$5 == "" || $3 !~ /^[0-9]+$/ { next ; }
$7 == "spawn-started" { openSessions[$5] = 1 ; next ; }
$7 == "spawn-failed" && nowEpoch - $3 <= 3600 {
	failedCounts[$5]++ ; memberNames[$5] = $6
	if ( !( $5 in lastAt ) || $3 > lastAt[$5] ) { lastAt[$5] = $3 ; lastSpid[$5] = $4 ; }
}
END {
	for ( sessionId in failedCounts ) {
		if ( failedCounts[sessionId] < 2 || ( sessionId in openSessions ) ) continue
		print sessionId, memberNames[sessionId], failedCounts[sessionId], int( ( nowEpoch - lastAt[sessionId] ) / 60 ), lastSpid[sessionId]
	}
}
