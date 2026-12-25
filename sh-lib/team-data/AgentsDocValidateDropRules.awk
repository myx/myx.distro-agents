#!/usr/bin/env awk

# Takes -v skipList (rule words, space separated) and fault rows, tab-separated, `<rule> <text> <value>`. Gives the rows whose rule is not in skipList.
BEGIN { skipCount = split( skipList, skipParts, " " ) ; for ( skipIndex = 1 ; skipIndex <= skipCount ; skipIndex++ ) { dropWords[skipParts[skipIndex]]++ ; } ; }
! ( $1 in dropWords )
