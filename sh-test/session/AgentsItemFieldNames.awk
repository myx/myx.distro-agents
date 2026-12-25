#!/usr/bin/env awk
## Takes -v fieldKey (a front-matter key with its colon and space), fieldRun, runHead (its first eight characters), otherRun (may be empty) and one item file.
## Prints `names` where the first line of that key names the run, `other` where it names the other run, else `none`.
FNR == 1 { fenceCount = 0 ; fieldFound = "none" ; }
$0 == "---" { fenceCount++ ; next ; }
fenceCount == 1 && index( $0, fieldKey ) == 1 {
	if ( index( $0, fieldRun ) || index( $0, runHead ) ) { fieldFound = "names" ; }
	else if ( otherRun != "" && index( $0, otherRun ) ) { fieldFound = "other" ; }
}
END { print fieldFound ; }
