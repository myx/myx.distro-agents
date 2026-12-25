#!/usr/bin/env awk

# Takes one reader file, with RIG_FUNCTION, RIG_CALL and RIG_OLD in the environment. Prints `<calls>:<splits>`, the lines of the function
# (of the whole file where the function is empty) that match the call pattern and that hold the old split text, or `no-function`.

BEGIN { funcName = ENVIRON["RIG_FUNCTION"] ; callPattern = ENVIRON["RIG_CALL"] ; oldText = ENVIRON["RIG_OLD"] ; inBody = ( funcName == "" ) ; funcSeen = ( funcName == "" ) ; }
funcName != "" && index( $0, funcName "(){" ) == 1 { inBody = 1 ; funcSeen = 1 ; next ; }
funcName != "" && inBody && $0 == "}" { inBody = 0 ; next ; }
!inBody { next ; }
{ if ( $0 ~ callPattern ) { callCount++ ; } ; if ( oldText != "" && index( $0, oldText ) > 0 ) { splitCount++ ; } ; }

END { if ( !funcSeen ) { printf "no-function" ; exit ; } ; printf "%d:%d", callCount, splitCount ; }
