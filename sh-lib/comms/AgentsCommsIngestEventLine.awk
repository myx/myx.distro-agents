#!/usr/bin/env awk

# Takes -v eventId, -v dirPath, -v lineBytes, -v headBytes and one event row, tab-separated (-F). Gives the row led by eventId. A text (field 6) over lineBytes goes whole to `<dirPath>/<message id>.body.txt` and stays in the row as its first headBytes.
{
	if ( length( $6 ) > lineBytes ) {
		$15 = $3 ".body.txt" ;
		printf "%s\n", $6 > ( dirPath "/" $15 ) ; close( dirPath "/" $15 ) ;
		$6 = substr( $6, 1, headBytes ) ;
	} ;
	outText = $1 ; for ( colAt = 2 ; colAt <= NF ; colAt++ ) { outText = outText "\t" $colAt ; } ;
	printf "%s\t%s\n", eventId, outText ;
}
