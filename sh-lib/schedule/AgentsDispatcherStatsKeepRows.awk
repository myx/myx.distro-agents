## Takes a runs.index as a file, and the ids of the runs read again in the environment DERIVE_IDS, one a line.
## Gives the rows after the header line whose first field is none of those ids.
BEGIN {
	idCount = split( ENVIRON["DERIVE_IDS"], idParts, "\n" ) ;
	for ( idNo = 1 ; idNo <= idCount ; idNo++ ) { skipId[idParts[idNo]] = 1 ; } ;
}
NR > 1 && !( $1 in skipId ) { print ; }
