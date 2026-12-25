#!/usr/bin/env awk

# Takes a shell file, with funcName set by -v to a function name and splitText to the text of a split. Prints `<splits>:<parse-calls>` for that function's own body:
# the lines holding splitText, and the lines calling AgentsToolsRoutineExecutorsParse other than by `type`.

index( $0, funcName "(){" ) == 1 { inBody = 1 ; next ; }

inBody && $0 == "}" { inBody = 0 ; next ; }

! inBody { next ; }

{ if ( index( $0, splitText ) > 0 ) { splitCount++ ; } ; if ( index( $0, "AgentsToolsRoutineExecutorsParse " ) > 0 && index( $0, "type AgentsToolsRoutineExecutorsParse " ) == 0 ) { callCount++ ; } ; }

END { printf "%d:%d", splitCount, callCount ; }
