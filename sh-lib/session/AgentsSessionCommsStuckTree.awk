## AgentsSessionCommsStuckTree.awk -- what a comms reader started, read from one listing of the host's processes.
## Takes: rows of `pid ppid command...` on input; readerPid, the reader; watchPid, its watch, by -v.
## Gives: a row `pid command...` for each process below readerPid that is neither watchPid nor below it, in the listing's order.
{ parentOf[$1] = $2 ; rowPid[NR] = $1 ; rowText[NR] = $0 ; }
END {
	for ( rowAt = 1 ; rowAt <= NR ; rowAt++ ) {
		walkPid = rowPid[rowAt] ;
		## The walk goes up from the row and ends at the watch, at the reader, or where the listing has no parent.
		for ( stepCount = 0 ; stepCount < 64 ; stepCount++ ) {
			if ( walkPid == watchPid || !( walkPid in parentOf ) ) { break ; }
			walkPid = parentOf[walkPid] ;
			if ( walkPid == readerPid ) {
				sub( /^[ \t]*[0-9]+[ \t]+[0-9]+[ \t]+/, "", rowText[rowAt] ) ;
				print rowPid[rowAt] " " rowText[rowAt] ;
				break ;
			}
		}
	}
}
