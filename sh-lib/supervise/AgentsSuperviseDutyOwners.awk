## Takes with awk -F'\t' the run records' rows and -v dutyKinds (the duty routine kinds, spaces apart); gives the owner of each open run of a duty routine.
BEGIN { kindCount = split( dutyKinds, kindList, " " ) ; }
$5 == "spawn-started" { for ( kindAt = 1 ; kindAt <= kindCount ; kindAt++ ) { if ( $9 ~ ( "\\." kindList[ kindAt ] "\\.routine\\.md$" ) ) { print $6 ; break ; } ; } ; }
