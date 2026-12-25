## Takes `<pid> <parent pid> <group id>` lines, -v groupId and ENVIRON["MDAT_REGISTRY_GROUP_STILL"] (pids, spaces or lines apart); gives those pids,
## then every process of that group that a given pid started, however deep.
BEGIN {
	stillTotal = split( ENVIRON["MDAT_REGISTRY_GROUP_STILL"], stillList, /[ \n]+/ ) ;
	for ( stillAt = 1 ; stillAt <= stillTotal ; stillAt++ ) { if ( stillList[stillAt] != "" ) { leftOf[stillList[stillAt]] = 1 ; print stillList[stillAt] ; } ; }
}
{ parentOf[$1] = $2 ; groupOf[$1] = $3 ; pidList[++pidTotal] = $1 ; }
END {
	do {
		grewFlag = 0 ;
		for ( pidAt = 1 ; pidAt <= pidTotal ; pidAt++ ) {
			onePid = pidList[pidAt] ;
			if ( ! ( onePid in leftOf ) && groupOf[onePid] == groupId && ( parentOf[onePid] in leftOf ) ) { leftOf[onePid] = 1 ; print onePid ; grewFlag = 1 ; }
		}
	} while ( grewFlag ) ;
}
