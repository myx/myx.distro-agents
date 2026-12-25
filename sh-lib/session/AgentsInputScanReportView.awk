## Takes one input scan report, -v reportFile (the same report, read ahead for the rows of the waiting session) and -v ownSession (the waiting session, may be empty); gives the
## view a report is summed by: token counters, scan times, the waiting session's own row and item are left out. A duty waits on inquiries alone: of its inbox only they are kept.
BEGIN {
	while ( ownSession != "" && ( getline ownLine < reportFile ) > 0 ) {
		if ( ownLine ~ /^## / ) { ownHeading = ownLine ; }
		else if ( ownLine == "session-id: " ownSession && ownHeading ~ /^## (pending|running|review|blocked|parked)\// ) { ownHeads[ ownHeading ] = 1 ; }
	}
	close( reportFile ) ;
}
!sumFirst && /[^ \t]/ { sumFirst = 1 ; sumDuty = ( $0 ~ /^# Work duty input scan: / ) ; }
sumBodyLeft > 0 { sumBodyLeft-- ; if ( sumKeep && $0 ~ /[^ \t]/ ) print ; next ; }
sumHead && /^body-lines: [0-9]+$/ { sumHead = 0 ; sumBodyLeft = substr( $0, 13 ) + 0 ; if ( sumKeep ) print ; next ; }
sumHead && $0 !~ /^## / { if ( sumKeep && $0 ~ /[^ \t]/ ) print ; next ; }
{ sumHead = 0 ; }
sumDuty && /^## inbox\// { sumHead = 1 ; sumKeep = ( $0 ~ /^## inbox\/inquiry-/ ) ; if ( sumKeep ) print ; next ; }
/^## / { sumRows = ( $0 == "## spawned sessions" ) ; sumOwn = ( $0 in ownHeads ) ; if ( sumOwn ) { ownName = $0 ; sub( /^## [a-z]+\//, "", ownName ) ; ownNames[ ownName ] = 1 ; } ; }
sumOwn { next ; }
{ sumNamed = 0 ; for ( ownName in ownNames ) { if ( index( $0, ownName ) > 0 ) { sumNamed = 1 ; break ; } ; } ; }
sumNamed { next ; }
sumRows && ownSession != "" && ( $2 == ownSession || $8 == ownSession ) { next ; }
sumDuty && /^## / { sumCut = ( $0 == "## Current Inbox Reflections" || $0 == "## Current Inbox Notes" || $0 == "## Other Inbox Items" ) ; }
sumDuty && $0 == "-- (end of scan) --" { sumCut = 0 ; }
sumCut { next ; }
sumDuty && /^\*\*NOTE:\*\* no new Active Inbox Inquiry Items -- / { next ; }
sumDuty && /^- inbox\// && $0 !~ /^- inbox\/inquiry-/ { next ; }
/^tokens(-total)?: in=[0-9]+ cache-read=[0-9]+ cache-write=[0-9]+ out=[0-9]+( \(incl\. [0-9]+ sub-sessions?\))?$/ { next ; }
/^# Work duty input scan: [^,]+, taken [0-9]+-[0-9]+-[0-9]+ [0-9]+:[0-9]+ [+-][0-9]+$/ { sub( /, taken .*$/, "" ) ; }
/^## board dependencies \(recomputed [^)]*\)$/ { sub( / \(recomputed [^)]*\)$/, "" ) ; }
/[^ \t]/ { print ; }
