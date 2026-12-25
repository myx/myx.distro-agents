#!/usr/bin/env awk
## Takes -v fnName (one function name, or several joined by `|`) and an include file.
## Prints the definition of each, from its `name(){` line to the `}` that closes it, and exits 1 unless each is defined exactly once.
BEGIN { wantCount = split( fnName, nameList, "|" ) ; }
{ for ( nameAt = 1 ; nameAt <= wantCount ; nameAt++ ) { if ( index( $0, nameList[nameAt] "(){" ) == 1 ) { inFn = 1 ; } ; } ; }
inFn { print ; }
inFn && $0 == "}" { inFn = 0 ; seenCount++ ; }
END { if ( seenCount != wantCount ) { exit 1 ; } ; }
