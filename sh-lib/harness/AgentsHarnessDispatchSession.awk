#!/usr/bin/env awk

# Takes dispatch item files and the environment MDAT_HARNESS_WANT_ID. Prints the name of the first file whose front matter holds a `session-id:` equal to it, and nothing where none does.
FNR == 1 { inFront = ( $0 == "---" ) ; next ; }
! inFront { next ; }
$0 == "---" { inFront = 0 ; next ; }
/^session-id:/ {
	idValue = $0 ;
	sub( /^session-id:[ \t]*/, "", idValue ) ;
	if ( idValue == ENVIRON["MDAT_HARNESS_WANT_ID"] ) { print FILENAME ; exit ; }
}
