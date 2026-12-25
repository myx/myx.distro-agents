#!/usr/bin/env awk
# The active epics a member may read, from the frontmatter of every active board item: one epic name a line.
# The owner and participants values are read through participantsHas (AgentsParticipantsParse.awk, preloaded).
FNR == 1 { fenceCount = 0 ; ownerText = "" ; partsText = "" ; linkText = "" ; }
$0 == "---" {
	if ( ++fenceCount < 2 ) { next ; }
	if ( memberName == "magic-coordinator" || participantsHas( ownerText, memberName ) || participantsHas( partsText, memberName ) ) {
		linkCount = split( linkText, linkPart, "[ ,]+" ) ;
		for ( linkIdx = 1 ; linkIdx <= linkCount ; linkIdx++ ) {
			linkName = linkPart[linkIdx] ; sub( /\.md$/, "", linkName ) ;
			if ( linkName ~ /^epic-blueprint-[A-Za-z0-9._-]+$/ ) { print linkName ; }
		}
	}
	nextfile ;
}
fenceCount != 1 { nextfile ; }
index( $0, "owner: " ) == 1 { ownerText = substr( $0, 8 ) ; next ; }
index( $0, "participants: " ) == 1 { partsText = substr( $0, 15 ) ; next ; }
/^(epic|spawned-by|references|tracks): / { linkText = linkText " " substr( $0, index( $0, ": " ) + 2 ) ; }
