#!/usr/bin/env awk

# Takes -v wantMember, -v wantRoutine, -v wantSince, -v wantLimit and the rows of runs.index, tab-separated. Gives `run<TAB>` and each row whose member (field 3), routine (4) and start date (8) fit the wants that are not empty, at most wantLimit rows where it is not empty.
( wantMember == "" || $3 == wantMember ) && ( wantRoutine == "" || $4 == wantRoutine ) && ( wantSince == "" || $8 >= wantSince ) { if ( wantLimit != "" && ++takenCount > wantLimit ) { exit ; } ; print "run\t" $0 ; }
