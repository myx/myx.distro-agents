## For the member workspace checks: the member names of a console's roots entries.
{ for ( fieldAt = 1 ; fieldAt <= NF ; fieldAt++ ) { sub( /=.*/, "", $fieldAt ) ; } ; print ; }
