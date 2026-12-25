## Takes with awk -F TAB the processes that still stand (`<pid> <start>` a line), a line `=`, then `<session> TAB <pid> <start>` for each pid file or lock a session keeps; gives
## `<session> alive <pid>` where a process named for the session still stands, else `<session> gone <pid named>`, one a session, in the order first met.
$0 == "=" { controlsRead = 1 ; next ; }
! controlsRead { controlsNow[$0] = 1 ; next ; }
{
	if (!( $1 in sessionAt )) { sessionAt[$1] = ++sessionTotal ; sessionOf[sessionTotal] = $1 ; }
	namedPid = $2 ; sub( / .*/, "", namedPid ) ;
	if (namedPid !~ /^[0-9]+$/) namedPid = "-" ;
	if ($2 in controlsNow) { if (!( $1 in livePid )) livePid[$1] = namedPid ; }
	else if (!( $1 in namedOf ) || namedOf[$1] == "-") namedOf[$1] = namedPid ;
}
END {
	for (sessionNo = 1 ; sessionNo <= sessionTotal ; sessionNo++) {
		sessionId = sessionOf[sessionNo] ;
		if (sessionId in livePid) print sessionId, "alive", livePid[sessionId] ;
		else print sessionId, "gone", namedOf[sessionId] ;
	}
}
