#!/usr/bin/env awk

# Takes the spawned-sessions registry, with -v wantThreads: threads spaced, a space at each end. Prints
# `<session> <thread>` where exactly one session owns one of them, else nothing.

$10 != "-" && index( wantThreads, " " $10 " " ) > 0 && ! ( $2 in sessionSeen ) { sessionSeen[$2] = 1 ; sessionCount++ ; joinRow = $2 " " $10 ; }

END { if ( sessionCount == 1 ) { print joinRow ; } ; }
