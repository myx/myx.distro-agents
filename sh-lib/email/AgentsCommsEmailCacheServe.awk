#!/usr/bin/env awk

# Takes -v floorUid, -v dirPath (the month folder) and its messages.txt. Gives each line whose UID is above floorUid, and under it the body file `<UID>.body.txt` of the folder where the line names one.
$1 + 0 <= floorUid + 0 { next ; }
{
	print ;
	if ( index( $0, " [body: " $1 ".body.txt]" ) ) {
		bodyPath = dirPath "/" $1 ".body.txt" ;
		while ( ( getline lineText < bodyPath ) > 0 ) { print lineText ; } ;
		close( bodyPath ) ;
	} ;
}
