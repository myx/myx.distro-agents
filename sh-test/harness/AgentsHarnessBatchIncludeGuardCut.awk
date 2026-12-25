## AgentsHarnessBatchIncludeGuardCut.awk -- writes its input with one guarded load of the CheckList store family taken
## out: the load nearest above the line holding `markerText`, and no more than `reachLines` lines above it. Takes
## `markerText`, the include's file name in `loadName`, and `reachLines`, in -v. Prints one refusal line and exits 1 where
## the marker's line is not exactly one, or where no such load stands within reach above it: a copy made from a guess
## proves nothing. Every line is kept but that one, including the call the load served, so the copy still parses and
## still calls.
{ lineText[NR] = $0
	if ( index( $0, markerText ) > 0 ) { if ( markerLine == 0 ) markerLine = NR ; markerCount++ ; }
}
END {
	if ( markerCount != 1 ) { printf "refused: the marker sits on %d lines, and one is needed\n", markerCount ; exit 1 ; }
	for ( lineAt = markerLine - 1 ; lineAt > 0 && markerLine - lineAt <= reachLines ; lineAt-- ) { if ( index( lineText[lineAt], loadName ) > 0 ) { loadLine = lineAt ; break ; } ; }
	if ( loadLine == 0 ) { printf "refused: no load of %s stands within %d lines above line %d\n", loadName, reachLines, markerLine ; exit 1 ; }
	for ( lineAt = 1 ; lineAt <= NR ; lineAt++ ) { if ( lineAt != loadLine ) print lineText[lineAt] ; }
}
