#!/usr/bin/env awk
## Takes -v rootPid and the lines `<pid> <parent pid>` of the process table.
## Prints each process under rootPid, at any depth, one pid a line.
{ parentMap[ $1 ] = $2 ; }
END {
	for ( procId in parentMap ) {
		topPid = procId ;
		hopCount = 0 ;
		while ( ( topPid in parentMap ) && topPid != rootPid && hopCount++ < 64 ) { topPid = parentMap[ topPid ] ; } ;
		if ( topPid == rootPid && procId != rootPid ) { print procId ; } ;
	} ;
}
