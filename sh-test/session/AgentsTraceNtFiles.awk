#!/usr/bin/env awk
## Takes an xtrace of `[` tests.
## Prints the word before each `-nt`, which is the file tested against the lock.
{ for ( fieldAt = 2 ; fieldAt < NF ; fieldAt++ ) { if ( $(fieldAt + 1) == "-nt" ) { print $fieldAt ; } ; } ; }
