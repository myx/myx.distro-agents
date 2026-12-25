#!/usr/bin/env awk

# Takes the rows of the spawned-sessions registry. Gives each folder (the first column) whose every row reads finished or failed (the thirteenth column).
NF >= 13 && $1 != "" {
	if ( $13 == "finished" || $13 == "failed" ) { settledFolders[$1] = 1 ; } else { unsettledFolders[$1] = 1 ; }
}
END {
	for ( goneFolder in settledFolders ) { if ( ! ( goneFolder in unsettledFolders ) ) { print goneFolder ; } ; }
}
