## Takes the spawn proxy includes; gives `<sites> <closing>`: the console launches that redirect their own output, and those of them closing fd 4.
index( $0, "AgentsToolsSpawnConsoleLaunch " ) && index( $0, "\"${spawnCliArgs[@]}\"" ) && index( $0, "\"$spawnContext\" >" ) > 0 {
	siteCount++
	if ( index( $0, "4>&-" ) > 0 ) { closedCount++ ; }
}
END { printf "%d %d", siteCount, closedCount ; }
