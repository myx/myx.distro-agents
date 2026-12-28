## For the member workspace checks: one field of the first logged call of one method.
## Takes: methodName, fieldName, then the fake curl's environment log.
$1 == methodName { for ( fieldAt = 2 ; fieldAt <= NF ; fieldAt++ ) { if ( index( $fieldAt, fieldName "=" ) == 1 ) { print substr( $fieldAt, length( fieldName ) + 2 ) ; exit ; } ; } ; }
