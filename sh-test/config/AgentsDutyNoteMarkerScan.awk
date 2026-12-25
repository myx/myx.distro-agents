#!/usr/bin/env awk

# Takes result files of the duty note writer. Prints `<bad> <marker>`: how many files do not hold exactly one `# Magic-Team duty note` heading line,
# and how many lines carry a marker byte.

FNR == 1 { if ( fileName != "" && headingCount != 1 ) { badCount++ ; } ; fileName = FILENAME ; headingCount = 0 ; }
$0 == "# Magic-Team duty note" { headingCount++ ; }
/\001/ { markerCount++ ; }

END { if ( fileName != "" && headingCount != 1 ) { badCount++ ; } ; printf "%d %d\n", badCount + 0, markerCount + 0 ; }
