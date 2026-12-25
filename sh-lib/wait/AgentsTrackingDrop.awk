#!/usr/bin/env awk

# Takes the tooling's own posts out of a rendering (AgentsSlackMessagesFormat.awk: a head line `<ts> | <user> |<annotations> <text>` for each
# message, and the lines under it) before anything decides whether the rendering holds input. The tooling marks what it posts itself: every
# tracking post (the session root, the start, end, notice and activity posts of event-track, AgentsTools.InternOpEventTrackPost.exec.include) carries
# `[tracking: <kind>]` and the spawn id of its session as `[session: <id>]`, out of the post's own metadata -- never a match on its words.
#
#   -v readingMember the reading member
#   -v awayIdText    the spawn ids of the sessions the reading member launched and that do not report to it, spaced (AgentsToolsTrackingDrop)
#
# What is dropped, with the lines under it: a tracking post of any kind but `handback` and `tooling`; a post the tooling sent itself (`tooling`, the
# internal sends of the tooling: DISMISSED, notes, alerts, inquiries) that is not ADDRESSED TO the reading member -- one that is, `... → *_member_*.`, is
# for that run and always stays: DISMISSED and whatever is addressed to a run reach its Wait; and a `handback` of a session in -v away -- a run the member
# launched that reports to nobody, or to somebody else, has nothing to hand back to the member. A `handback` of any other session is a run reporting
# to the member, and stays: it is news. A message with no `[tracking:` annotation is a person's or a member's, and stays.
# Every closing brace is preceded by a `;`.

BEGIN {
	awayCount = split(awayIdText, awayId, " ") ;
	keepLine = 1 ;
}

# Whether the text of a head line is addressed to the member: its header's addressee line, `... → *_member_*.`
function addressedTo(headText,   arrowAt, toPart, endPos) {
	gsub(/[\r\n\t]+/, " ", headText) ;
	arrowAt = index(headText, " \342\206\222 ") ;
	if ( arrowAt == 0 ) { return 0 ; }
	toPart = substr(headText, arrowAt + 5) ;
	endPos = index(toPart, ". ") ;
	if ( endPos > 0 ) { toPart = substr(toPart, 1, endPos - 1) ; }
	return ( readingMember != "" && index(toPart, "*_" readingMember "_*") > 0 ) ;
}

function isAway(sessionId,   awayAt) {
	for ( awayAt = 1 ; awayAt <= awayCount ; awayAt++ ) {
		if ( awayId[awayAt] == sessionId ) { return 1 ; }
	}
	return 0 ;
}

/^[0-9]+\.[0-9]+ \| / {
	restText = $0 ;
	sub(/^[^|]*\| [^|]*\|/, "", restText) ;
	trackKind = "" ; sessionId = "" ;
	while ( match(restText, /^ \[[^]]*\]/) ) {
		annText = substr(restText, RSTART + 1, RLENGTH - 1) ;
		restText = substr(restText, RSTART + RLENGTH) ;
		if ( annText ~ /^\[tracking: / ) { trackKind = annText ; sub(/^\[tracking: /, "", trackKind) ; sub(/\]$/, "", trackKind) ; }
		if ( annText ~ /^\[session: / ) { sessionId = annText ; sub(/^\[session: /, "", sessionId) ; sub(/\]$/, "", sessionId) ; }
	}
	keepLine = 1 ;
	if ( trackKind != "" ) {
		if ( trackKind == "tooling" ) { keepLine = addressedTo(restText) ; }
		else if ( trackKind != "handback" ) { keepLine = 0 ; }
		else if ( sessionId != "" && isAway(sessionId) ) { keepLine = 0 ; }
	}
}

keepLine { print ; }
