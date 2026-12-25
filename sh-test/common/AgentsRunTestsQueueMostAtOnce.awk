#!/usr/bin/env awk
## Takes the rig's shared log; gives the most tests that were running at one time, by its BEGIN and END lines.
$1 == "BEGIN" { atOnce++ ; if ( atOnce > mostAtOnce ) { mostAtOnce = atOnce ; } ; }
$1 == "END" { atOnce-- ; }
END { print mostAtOnce + 0 ; }
