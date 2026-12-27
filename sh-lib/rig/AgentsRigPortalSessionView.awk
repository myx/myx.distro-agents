## AgentsRigPortalSessionView.awk -- the rows of one session (`--manager-session-read`, then for tier-owner `--manager-session-transcript-read`) as the frame `management-start` of the rig portal:
## {device, state, members, steps, said}. `steps` holds the lines of the checklists as [done or empty, text], `said` the lines of the transcript as [member, text, time]. Below tier-admin both are empty, and `said` is for tier-owner alone, whatever the rows hold.
## Use as `LC_ALL=C awk -v sessionId=<id> -v viewerTier=<tier> -f AgentsRigJsonEmit.awk -f AgentsRigPortalSessionView.awk`.
BEGIN { FS = "\t" ; }
$1 == "session" { stateWord = $4 ; next ; }
$1 == "run" && $4 != "-" { if ( ! runSeen[$4]++ ) { memberNames = memberNames ( memberNames == "" ? "" : ", " ) $4 ; } next ; }
viewerTier != "tier-owner" && viewerTier != "tier-admin" { next ; }
$1 == "checklist" && $4 ~ /^- \[[x ]\] / { stepMarks[++stepCount] = ( substr( $4, 4, 1 ) == "x" ? "done" : "" ) ; stepTexts[stepCount] = substr( $4, 7 ) ; next ; }
$1 == "feed" && viewerTier == "tier-owner" { saidNames[++saidCount] = $4 ; saidTexts[saidCount] = $7 ; saidTimes[saidCount] = $2 ; next ; }
END {
	printf "{\"command\":\"management-start\",\"arguments\":{\"device\":\"" ; emitText( sessionId )
	printf "\",\"state\":\"" ; emitText( stateWord )
	printf "\",\"members\":\"" ; emitText( memberNames )
	printf "\",\"steps\":["
	for ( stepIndex = 1 ; stepIndex <= stepCount ; stepIndex++ ) { printf "%s[\"%s\",\"", ( stepIndex > 1 ? "," : "" ), stepMarks[stepIndex] ; emitText( stepTexts[stepIndex] ) ; printf "\"]" ; }
	printf "],\"said\":["
	for ( saidIndex = 1 ; saidIndex <= saidCount ; saidIndex++ ) {
		printf "%s[\"", ( saidIndex > 1 ? "," : "" ) ; emitText( saidNames[saidIndex] )
		printf "\",\"" ; emitText( saidTexts[saidIndex] )
		printf "\",\"" ; emitText( saidTimes[saidIndex] )
		printf "\"]"
	}
	print "]}}"
}
