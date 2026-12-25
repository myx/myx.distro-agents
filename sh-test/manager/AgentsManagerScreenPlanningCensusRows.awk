#!/usr/bin/env awk
## Takes the lines of the left window. Prints the state words under "Board items by state" on one line, each with its count when showCount is 1.
/^Board items by state[[:space:]]*$/ { censusSeen = 1 ; next ; }
censusSeen && $2 ~ /^[0-9]+$/ { printf "%s%s", sepText, ( showCount ? $1 "=" $2 : $1 ) ; sepText = " " ; }
END { print "" ; }
