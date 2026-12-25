#!/usr/bin/env awk

# Takes -v lockOwned (yes or no) and a note. Gives the lines of its frontmatter that carry a lock-owned key (type, from, date, owner, state, recheck-date, session-id) where lockOwned is yes, and the other lines where it is no.
NR == 1 { if ( $0 == "---" ) { frontOn = 1 ; } ; next ; }
frontOn {
	if ( $0 == "---" ) { exit ; } ;
	if ( ( $0 ~ /^(type|from|date|owner|state|recheck-date|session-id): / ) == ( lockOwned == "yes" ) ) { print ; } ;
}
