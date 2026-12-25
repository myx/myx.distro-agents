#!/usr/bin/env awk
## Takes one argument list of a spawn start.
## Prints the word after `--conversation`, or `-` where the list has none.
{ for ( fieldAt = 1 ; fieldAt < NF ; fieldAt++ ) { if ( $fieldAt == "--conversation" ) { print $( fieldAt + 1 ) ; foundFlag = 1 ; exit ; } ; } ; }
END { if ( ! foundFlag ) { print "-" ; } ; }
