#!/usr/bin/env awk

# Takes -F TAB, the environment OWED_BAD_KEYS (keys, a line each) and the owed store. Gives the store without the rows whose key (column 2) is one of them.
BEGIN { badCount = split( ENVIRON["OWED_BAD_KEYS"], badKeyList, "\n" ) ; for ( badAt = 1 ; badAt <= badCount ; badAt++ ) { dropMap[badKeyList[badAt]] = 1 ; } ; }
! ( $2 in dropMap )
