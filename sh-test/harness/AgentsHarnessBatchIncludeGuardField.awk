#!/usr/bin/env awk
## Takes the output of the include-guard scan and `fieldName`, the name of one field of its SCAN line.
## Prints that field's value, and nothing where the output has no SCAN line or the line has no such field.
$1 == "SCAN" { for ( fieldAt = 2 ; fieldAt <= NF ; fieldAt++ ) { if ( index( $(fieldAt), fieldName "=" ) == 1 ) { print substr( $(fieldAt), length( fieldName ) + 2 ) ; exit ; } ; } ; }
