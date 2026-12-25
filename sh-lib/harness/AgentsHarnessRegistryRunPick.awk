## Takes the measured rows of the spawned-sessions registry (16 words a row), with the handle wanted, a session id or a spawn id, in the environment MDAT_HARNESS_WANT_ID;
## gives the newest run of the session the handle names, as the lines `run <spawn>`, `live <word>`, `state <word>` and `how ...`, or nothing where no row names it.
NF != 16 { next ; }
{
	rowCount++
	rowSession[rowCount] = $2
	rowSpawn[rowCount] = $8
	rowLive[rowCount] = $12
	rowState[rowCount] = $13
	rowStarted[rowCount] = $14
	if ($2 == ENVIRON["MDAT_HARNESS_WANT_ID"] || $8 == ENVIRON["MDAT_HARNESS_WANT_ID"]) { wantSession = $2 ; }
}
END {
	if (wantSession == "") { exit ; }
	for (rowIdx = 1 ; rowIdx <= rowCount ; rowIdx++) {
		if (rowSession[rowIdx] != wantSession) { continue ; }
		runCount++
		if (pickIdx > 0 && rowStarted[rowIdx] < pickStart) { continue ; }
		pickIdx = rowIdx ; pickStart = rowStarted[rowIdx] ;
	}
	printf "run %s\nlive %s\nstate %s\nhow the spawned-sessions registry (session %s, its newest run %s of %s)\n", rowSpawn[pickIdx], rowLive[pickIdx], rowState[pickIdx], wantSession, rowSpawn[pickIdx], runCount
}
