#!/usr/bin/env awk

# Takes -v wantPrefix, -v wantRef and a grants file of colon-separated lines. Gives exit 0 where a line opens with wantPrefix and ends with the field wantRef, else exit 1. Prints nothing.
$NF == wantRef && index( $0, wantPrefix ) == 1 { lineFound = 1 ; exit ; }
END { exit ! lineFound ; }
