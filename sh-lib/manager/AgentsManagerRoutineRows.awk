## Takes the fifteen TAB-separated fields of a routine, a row each, of the manager routine list.
## Gives each row with the whitespace of a field turned to `_`, an empty field turned to `-`, and the state (eleventh) and last run (twelfth) added as `never` and `-`: a row is its seventeen fields.
BEGIN { OFS = "\t" ; }
{
	for ( fieldAt = 1 ; fieldAt <= 15 ; fieldAt++ ) {
		gsub( /^[ \t]+|[ \t]+$/, "", $fieldAt ) ; gsub( /[ \t]+/, "_", $fieldAt ) ;
		if ( $fieldAt == "" ) { $fieldAt = "-" ; }
	}
	print $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, "never", "-", $11, $12, $13, $14, $15 ;
}
