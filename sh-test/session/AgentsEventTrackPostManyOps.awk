## For AgentsEventTrackPostCheck: the operations LinesMany makes, as OpsOf names them. Takes: lineTotal.
BEGIN { for ( lineNo = 1 ; lineNo <= lineTotal ; lineNo++ ) { printf "%d v%d ", lineNo, lineNo ; } ; }
