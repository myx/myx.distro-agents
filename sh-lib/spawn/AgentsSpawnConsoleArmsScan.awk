#!/usr/bin/env awk
## Takes a workspace console script; prints which arms it carries: cli configured participants.
index( $0, "--cli)" ) { cliSeen = 1 ; }
index( $0, "cli-configured" ) { configuredSeen = 1 ; }
index( $0, "MDAT_SPAWN_LAUNCH_MARKER" ) { markerSeen = 1 ; }
index( $0, "MDAT_SPAWN_PARTICIPANTS" ) { participantsSeen = 1 ; }
END {
	if ( cliSeen ) { printf "cli " ; }
	if ( configuredSeen && markerSeen ) { printf "configured " ; }
	if ( participantsSeen ) { printf "participants " ; }
}
