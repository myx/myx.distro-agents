## Takes the table of sessions (the 13-word rows of the spawned-sessions render, with its other lines around them), -v namedText (the sessions a running, review, blocked or parked
## item names, spaces apart) and -v registryPath (the registry, read ahead for the moment each run started); gives the table with every live session and each session an item names,
## newest first, in the place of the rows, and one counted line for the ended ones nothing names.
BEGIN { while ( ( getline registryLine < registryPath ) > 0 ) { split( registryLine, registryField, " " ) ; startedAt[ registryField[8] ] = registryField[12] ; } close( registryPath ) ; namedText = " " namedText ; }
NF == 13 && $1 != "columns:" && $12 ~ /^(running|gone|remote|unknown)$/ {
	if ( rowSlot == 0 ) { rowSlot = ++lineCount ; lineText[lineCount] = "" ; }
	if ( $12 == "running" || $13 == "waiting" || index( namedText, " " $2 " " ) > 0 || index( namedText, " " $8 " " ) > 0 ) { rowCount++ ; rowStart[rowCount] = startedAt[$8] ; rowText[rowCount] = $0 ; }
	else { leftOut++ ; }
	next ;
}
{ lineText[++lineCount] = $0 ; }
END {
	for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) { rowOrder[rowAt] = rowAt ; }
	for ( rowAt = 2 ; rowAt <= rowCount ; rowAt++ ) {
		movingRow = rowOrder[rowAt] ; sortAt = rowAt - 1 ;
		while ( sortAt >= 1 && rowStart[rowOrder[sortAt]] < rowStart[movingRow] ) { rowOrder[sortAt + 1] = rowOrder[sortAt] ; sortAt-- ; }
		rowOrder[sortAt + 1] = movingRow ;
	}
	for ( lineAt = 1 ; lineAt <= lineCount ; lineAt++ ) {
		if ( lineAt != rowSlot ) { print lineText[lineAt] ; continue ; }
		for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) { print rowText[rowOrder[rowAt]] ; }
		if ( leftOut > 0 ) { printf "... and %d ended sessions not shown: no board item in running, review, blocked or parked names them\n", leftOut ; }
	}
}
