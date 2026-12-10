#!/usr/bin/env awk

# Takes `pid ppid comm` of every process, with -v rootPid (the runner) and selfPid (the caller's own shell).
# Prints what ends the runner's driver: TERM for each child of the runner, then KILL for all under those; a tee is left.

{ parentOf[$1] = $2 ; commandOf[$1] = $3 ; }

END {
	for ( processId in parentOf ) {
		if ( processId == selfPid || processId == rootPid ) { continue ; } ;
		topId = processId ; hopCount = 0 ;
		while ( ( topId in parentOf ) && parentOf[topId] != rootPid && topId != selfPid && hopCount++ < 64 ) { topId = parentOf[topId] ; } ;
		if ( ! ( topId in parentOf ) || parentOf[topId] != rootPid || topId == selfPid || commandOf[topId] ~ /(^|\/)tee$/ ) { continue ; } ;
		if ( topId == processId ) { firstRows = firstRows "TERM " processId "\n" ; } else { restRows = restRows "KILL " processId "\n" ; } ;
	} ;
	printf "%s%s", firstRows, restRows ;
}
