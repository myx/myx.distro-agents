#!/usr/bin/env awk

# Takes rows of four or more TAB-separated fields, the member first. Gives each member that has more than one row, a line each.
NF >= 4 { memberCount[$1]++ ; }
END {
	for ( memberName in memberCount ) {
		if ( memberCount[memberName] > 1 ) { print memberName ; }
	}
}
