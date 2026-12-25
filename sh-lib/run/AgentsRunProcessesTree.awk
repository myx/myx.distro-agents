## Takes `<pid> <parent pid>` lines, -v askingPid, ENVIRON["MDAT_REGISTRY_RUN_OWN"] and ENVIRON["MDAT_REGISTRY_RUN_OTHERS"] (pids, spaces or lines apart);
## gives the pids of the run's own processes and every process they started. A run of another spawn and the process that started it are not entered,
## nor is the asking process nor any process it descends from.
BEGIN {
	ownTotal = split( ENVIRON["MDAT_REGISTRY_RUN_OWN"], ownList, /[ \n]+/ ) ;
	for ( ownAt = 1 ; ownAt <= ownTotal ; ownAt++ ) { if ( ownList[ownAt] != "" ) { ownRun[ownList[ownAt]] = 1 ; } ; }
	otherTotal = split( ENVIRON["MDAT_REGISTRY_RUN_OTHERS"], otherList, /[ \n]+/ ) ;
	for ( otherAt = 1 ; otherAt <= otherTotal ; otherAt++ ) { if ( otherList[otherAt] != "" ) { otherRun[otherList[otherAt]] = 1 ; } ; }
}
{ parentOf[$1] = $2 ; pidList[++pidTotal] = $1 ; }
END {
	for ( otherPid in otherRun ) {
		notEntered[otherPid] = 1 ;
		onePid = parentOf[otherPid] "" ;
		if ( onePid != "" && ! ( onePid in otherRun ) && ! ( onePid in ownRun ) ) { notEntered[onePid] = 1 ; }
	}
	for ( onePid = askingPid "" ; onePid != "" && ( onePid + 0 ) > 1 && ! ( onePid in askedBy ) ; onePid = parentOf[onePid] "" ) { askedBy[onePid] = 1 ; notEntered[onePid] = 1 ; }
	for ( ownAt = 1 ; ownAt <= ownTotal ; ownAt++ ) {
		onePid = ownList[ownAt] ;
		if ( onePid == "" || ( onePid in askedBy ) || ( onePid in startedBy ) ) { continue ; }
		startedBy[onePid] = 1 ; print onePid ;
	}
	do {
		grewFlag = 0 ;
		for ( pidAt = 1 ; pidAt <= pidTotal ; pidAt++ ) {
			onePid = pidList[pidAt] ;
			if ( ! ( onePid in startedBy ) && ! ( onePid in notEntered ) && ( parentOf[onePid] in startedBy ) ) { startedBy[onePid] = 1 ; print onePid ; grewFlag = 1 ; }
		}
	} while ( grewFlag ) ;
}
