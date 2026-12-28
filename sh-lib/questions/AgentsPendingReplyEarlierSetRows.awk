#!/usr/bin/env awk
## Takes -v wantFor (the members a new set is for, space-separated) and one permission set's `<id>.set`.
## Prints its item and entry rows, marked to sort first and second, and `2other` where the set was not for every member wanted.
$0 ~ /^item: / { print "0" $0 ; }
$0 ~ /^entry: / { print "1" $0 ; }
$0 ~ /^participants: / { forText = " " substr( $0, 15 ) " " ; }
END {
	wantCount = split( wantFor, wantNames, " " ) ;
	for ( wantAt = 1 ; wantAt <= wantCount && index( forText, " " wantNames[wantAt] " " ) ; wantAt++ ) { ; }
	if ( wantCount == 0 || wantAt <= wantCount ) { print "2other" ; }
}
