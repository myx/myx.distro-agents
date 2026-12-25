## Takes the rows of the manager routine list, seventeen TAB-separated fields, and the environment MDAT_ROUTINE_STATS: the rows of `--routine-stats`, one a line.
## Gives each row with its state (eleventh) and last run (twelfth) read from those rows by the routine file name (second field): `running` where a run runs, else how the last run ended, and `never` and `-` for no run.
BEGIN {
	FS = "\t" ; OFS = "\t" ;
	statCount = split( ENVIRON["MDAT_ROUTINE_STATS"], statLines, "\n" ) ;
	for ( statAt = 1 ; statAt <= statCount ; statAt++ ) {
		split( statLines[statAt], statWords, "\t" ) ;
		if ( statWords[1] == "routine" && statWords[2] != "" ) { runningNow[statWords[2]] = statWords[6] + 0 ; lastRun[statWords[2]] = statWords[7] ; lastHow[statWords[2]] = statWords[8] ; ranSet[statWords[2]] = 1 ; }
	}
}
{
	stateText = "never" ; whenText = "-" ;
	if ( $2 in ranSet ) {
		whenText = lastRun[$2] ; gsub( /[ \t]+/, "_", whenText ) ; if ( whenText == "" ) { whenText = "-" ; }
		stateText = ( runningNow[$2] > 0 ) ? "running" : lastHow[$2] ; sub( /^spawn-/, "", stateText ) ; if ( stateText == "" ) { stateText = "never" ; }
	}
	$11 = stateText ; $12 = whenText ;
	print ;
}
