#!/usr/bin/env awk

# Takes a shell file, with the environment names RIG_FUNCTION (a function name, empty for the whole file), RIG_CALL (an ERE) and RIG_OLD (a text, may be empty). Prints `<calls>:<splits>` for that function's body:
# the lines matching RIG_CALL, and the lines holding RIG_OLD. Prints `no-function` where the function is not in the file.

BEGIN { funcName = ENVIRON["RIG_FUNCTION"] ; callPattern = ENVIRON["RIG_CALL"] ; oldText = ENVIRON["RIG_OLD"] ; inBody = ( funcName == "" ) ; funcSeen = ( funcName == "" ) ; }

funcName != "" && index( $0, funcName "(){" ) == 1 { inBody = 1 ; funcSeen = 1 ; next ; }

funcName != "" && inBody && $0 == "}" { inBody = 0 ; next ; }

! inBody { next ; }

{ if ( $0 ~ callPattern ) { callCount++ ; } ; if ( oldText != "" && index( $0, oldText ) > 0 ) { splitCount++ ; } ; }

END { if ( ! funcSeen ) { printf "no-function" ; exit ; } ; printf "%d:%d", callCount, splitCount ; }
