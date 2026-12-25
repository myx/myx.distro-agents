#!/usr/bin/env awk

# Takes -F TAB, -v wantKind and the findings of the board's dependency recompute. Gives the second column of each finding of that kind, joined by blanks on one line, or `none`.
$1 == wantKind { if ( rowCount++ ) { printf " " ; } ; printf "%s", $2 ; }
END { print ( rowCount ? "" : "none" ) ; }
