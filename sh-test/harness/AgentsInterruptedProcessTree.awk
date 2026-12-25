#!/usr/bin/env awk
## Takes `ps -A -o pid= -o ppid=` lines and `rootPid`.
## Prints the pid of every process that stands under `rootPid`, one a line, and not `rootPid` itself.
{ parentPid[ $1 ] = $2 ; }
END { for ( procId in parentPid ) { topPid = procId ; hopCount = 0 ; while ( ( topPid in parentPid ) && topPid != rootPid && hopCount++ < 64 ) { topPid = parentPid[ topPid ] ; } ; if ( topPid == rootPid && procId != rootPid ) { print procId ; } ; } ; }
