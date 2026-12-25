#!/usr/bin/env awk

# Takes a grants index, with seatVerb and seatGlob set by -v. Prints `all-one` where every member the index carries holds a row of that verb and glob exactly once,
# `no-member` where the index carries no member, else `<members holding it once>/<members the index carries>`.

$2 ~ /^(read|write|approve|tool|deny-read|deny-write|unresolved)$/ { memberSet[$1] = 1 ; }

$2 == seatVerb && $3 == seatGlob { heldCount[$1]++ ; }

END {
	allCount = 0 ;
	for ( memberName in memberSet ) { allCount++ ; }
	if ( allCount == 0 ) { print "no-member" ; exit ; }
	seatedCount = 0 ;
	for ( memberName in memberSet ) { if ( ( memberName in heldCount ) && heldCount[memberName] == 1 ) { seatedCount++ ; } ; }
	if ( seatedCount == allCount ) { print "all-one" ; exit ; }
	printf "%d/%d\n", seatedCount, allCount ;
}
