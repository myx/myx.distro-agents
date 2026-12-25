#!/usr/bin/env awk
## Takes the item blocks of a session context section, each opened by a `## ` line. Prints the count of those blocks, 0 where there are none.
/^## / {
	blockCount++ ;
}
END {
	print blockCount + 0 ;
}
