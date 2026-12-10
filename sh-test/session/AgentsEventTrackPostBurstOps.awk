## For AgentsEventTrackPostCheck: the markers of two bursts, in the order they are to be posted.
BEGIN { for ( partNo = 1 ; partNo <= 2 ; partNo++ ) { partName = ( partNo == 1 ? "A" : "B" ) ; for ( lineNo = 1 ; lineNo <= 20 ; lineNo++ ) { printf "part-%s-%03d rev-%s-%03d ", partName, lineNo, partName, lineNo ; } ; } ; }
