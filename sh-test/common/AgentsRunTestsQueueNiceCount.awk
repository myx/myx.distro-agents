#!/usr/bin/env awk
## Takes the rig's shared log; gives `<tests> <not lowered>`: its NICE lines, and those of them under nice 10.
$1 == "NICE" { niceCount++ ; if ( $3 + 0 < 10 ) { badCount++ ; } ; }
END { printf "%d %d", niceCount, badCount ; }
