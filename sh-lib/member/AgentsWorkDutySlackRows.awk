## Takes the output of a Slack collect of a work duty, with -v leanMode, -v memberName, -v memberId and -v pairText (`<Slack id>=<name>` pairs, spaced); gives the rows that arrived, without the wait's own marker lines.
## A team-channel row that names someone else is labelled `# addressed to <names>: for your knowledge, not yours to answer`. In lean mode a team-channel row is kept only where it names the member, the others are counted
## in the two closing lines: rows that name nobody, and rows that name other members.
BEGIN { pairCount = split( pairText, pairList, " " ) ; for ( pairNo = 1 ; pairNo <= pairCount ; pairNo++ ) { split( pairList[pairNo], pairParts, "=" ) ; nameOf[pairParts[1]] = pairParts[2] ; } ; }
/^# arrived on: / { rowsShown = 1 ; teamRow = ( index( $0, "slack:magic-team" ) > 0 ) ; }
/^# in / { teamRow = 0 ; }
!rowsShown || $0 ~ /^# (--- what that source holds now follows ---|--- end ---)$/ || $0 ~ /^(WAIT-|# returned: )/ { next ; }
leanMode && teamRow && /^[0-9]+\.[0-9]+ \| / {
	if ( ( memberId != "" && index( $0, "<@" memberId ">" ) > 0 ) || index( $0, "@" memberName ) > 0 ) { print ; next ; }
	if ( index( $0, "<@" ) > 0 ) { knowCount++ ; } else { plainCount++ ; }
	next ;
}
teamRow && /^[0-9]+\.[0-9]+ \| / && index( $0, "<@" ) > 0 && ( memberId == "" || index( $0, "<@" memberId ">" ) == 0 ) && index( $0, "@" memberName ) == 0 {
	nameText = "" ; restText = $0
	while ( match( restText, /<@[A-Z0-9]+>/ ) ) { mentionId = substr( restText, RSTART + 2, RLENGTH - 3 ) ; nameText = nameText ( nameText == "" ? "" : ", " ) ( mentionId in nameOf ? nameOf[mentionId] : mentionId ) ; restText = substr( restText, RSTART + RLENGTH ) ; }
	print "# addressed to " nameText ": for your knowledge, not yours to answer"
}
{ print ; }
END {
	if ( ! leanMode ) { exit ; }
	printf "# team-channel rows left out: %d -- they name nobody; read the channel with --slack-read magic-team\n", plainCount ;
	printf "# for-your-knowledge rows left out: %d -- they name other members; read the channel with --slack-read magic-team\n", knowCount ;
}
