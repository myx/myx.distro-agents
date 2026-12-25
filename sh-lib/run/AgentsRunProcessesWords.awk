## Takes a process list, a line a process, its pid first or not; gives the run id each line names: the word after `--session-id`, or after `--resume` where
## `--fork-session --session-id <id>` follows it, then that id. A process of the tooling itself is no run. With ENVIRON["MDAT_REGISTRY_RUN_AS"] a spawn id,
## gives the pid of each line running as that id instead.
function toolingWord( wordText,   partList, baseName ) {
	## The tooling is the dispatcher and every tool file (sh-lib/harness/AgentsContext.FrontTable.decl.include): a process of one is no run.
	baseName = wordText ; if ( split( wordText, partList, "/" ) > 1 ) { baseName = partList[ split( wordText, partList, "/" ) ] ; }
	return ( baseName ~ /^(DistroAgents[A-Za-z]*|Agent[A-Za-z]*Tools)\.fn\.sh$/ ) ;
}
function runsAs( runId ) {
	if ( runWanted == "" ) { print runId ; }
	else if ( ( runId "" ) == runWanted && pidWord != "" ) { print pidWord ; }
}
BEGIN { runWanted = ENVIRON["MDAT_REGISTRY_RUN_AS"] "" ; }
{
	wordAt = ( $1 ~ /^[0-9]+$/ ) ? 2 : 1 ;
	pidWord = ( wordAt == 2 ) ? $1 : "" ;
	if ( toolingWord( $wordAt ) || toolingWord( $( wordAt + 1 ) ) ) { next ; }
	for ( ; wordAt < NF ; wordAt++ ) {
		if ( $wordAt == "--session-id" ) { runsAs( $( wordAt + 1 ) ) ; break ; }
		if ( $wordAt == "--resume" ) {
			if ( $( wordAt + 2 ) == "--fork-session" && $( wordAt + 3 ) == "--session-id" && $( wordAt + 4 ) != "" ) { runsAs( $( wordAt + 4 ) ) ; }
			else { runsAs( $( wordAt + 1 ) ) ; }
			break ;
		}
	}
}
