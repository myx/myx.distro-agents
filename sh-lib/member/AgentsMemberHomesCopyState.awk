#!/usr/bin/env awk

# Takes -F TAB and rows `<link kind><TAB><physical folder>`, one for each copy of a member. Gives `one` where every row names one folder, `source-local` for one source copy with every other copy under a .local, `all-local` for no source copy with every copy under a .local, else `differ`.
!( $2 in rankMap ) { rankMap[$2] = 0 ; copyCount++ ; }
$1 == "source-symlink" || $1 == "source-declared" { rankMap[$2] = 2 ; next ; }
$1 == ".local-symlink" && rankMap[$2] < 1 { rankMap[$2] = 1 ; }
END {
	for ( copyDir in rankMap ) { rankCount[rankMap[copyDir]]++ ; } ;
	if ( copyCount < 2 ) { print "one" ; } else if ( rankCount[0] || rankCount[2] > 1 ) { print "differ" ; } else if ( rankCount[2] ) { print "source-local" ; } else { print "all-local" ; } ;
}
