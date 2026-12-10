#!/usr/bin/env awk

# Takes rows of member, newest, human, passed and count, TAB-separated. Prints one row a member: member, count,
# newest, human, passed.

NF {
	memberSeen[$1] = 1
	if ( ( $2 "" ) > ( newestTs[$1] "" ) ) newestTs[$1] = $2
	if ( ( $3 "" ) > ( humanTs[$1] "" ) ) humanTs[$1] = $3
	if ( ( $4 "" ) > ( passedTs[$1] "" ) ) passedTs[$1] = $4
	newCount[$1] += $5
}
END { for ( memberName in memberSeen ) print memberName "\t" newCount[memberName] "\t" newestTs[memberName] "\t" humanTs[memberName] "\t" passedTs[memberName] ; }
