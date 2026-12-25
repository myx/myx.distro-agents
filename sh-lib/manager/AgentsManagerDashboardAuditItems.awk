#!/usr/bin/env awk
## Takes the audit's file names, relative to it, and -v auditMonth (YYYY-MM); prints `<items> <of this month> <newest stamp or ->`.
{ itemCount++ ; itemName = $0 ; monthFolder = "" ; if ( index( itemName, "/" ) ) { monthFolder = substr( itemName, 1, index( itemName, "/" ) - 1 ) ; sub( /^[^\/]*\//, "", itemName ) ; }
  itemStamp = "" ; if ( match( itemName, /[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T[0-9][0-9][0-9][0-9]/ ) ) itemStamp = substr( itemName, RSTART, RLENGTH )
  if ( itemStamp > newestStamp ) newestStamp = itemStamp
  if ( monthFolder == auditMonth || ( monthFolder == "" && itemStamp != "" && substr( itemStamp, 1, 4 ) "-" substr( itemStamp, 5, 2 ) == auditMonth ) ) inMonth++ ; }
END { printf "%d %d %s\n", itemCount, inMonth, ( newestStamp == "" ? "-" : newestStamp ) ; }
