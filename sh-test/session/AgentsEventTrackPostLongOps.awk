## For AgentsEventTrackPostCheck: the operations LinesLong makes, as OpsOf names them. Takes: lineTotal.
BEGIN { for ( lineNo = 1 ; lineNo <= lineTotal ; lineNo++ ) { printf "%d ", lineNo ; if ( lineNo % 25 == 0 ) { printf "v%d ", lineNo ; } ; } ; }
