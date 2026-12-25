#!/usr/bin/env awk
## Takes -v threadWhere and the resolved stream of a session chat, tab separated, thread in field 3 and ts in field 2. Prints the newest ts of that thread, compared as text, and an empty line where it holds none.
$3 == threadWhere && $2 ~ /^[0-9]+\.[0-9]+$/ && ( $2 "" ) > ( newestTs "" ) {
	newestTs = $2 ;
}
END {
	print newestTs ;
}
