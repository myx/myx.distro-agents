#!/usr/bin/env awk

# Takes one line of the three words status, resolved-at and exit-code of a spawn record. Gives the same three words with `-` for each that is empty.
{ for ( fieldIndex = 1 ; fieldIndex <= 3 ; fieldIndex++ ) { if ( $fieldIndex == "" ) { $fieldIndex = "-" ; } ; } ; print $1, $2, $3 ; }
