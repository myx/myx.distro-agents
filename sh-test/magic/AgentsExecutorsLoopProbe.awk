#!/usr/bin/env awk

# Takes the rule-set file of the validator. Prints `<splits>:<parse-calls>` for its `for routineKeyName in executors invitees maintainers` loop, up to its `done` line:
# the lines holding the split `routineLine//,/ }`, and the lines calling `AgentsToolsRoutineExecutorsParse members `.

/for routineKeyName in executors invitees maintainers/ { inLoop = 1 ; }

inLoop {
	if ( index( $0, "routineLine//,/ }" ) > 0 ) { splitCount++ ; }
	if ( index( $0, "AgentsToolsRoutineExecutorsParse members " ) > 0 ) { callCount++ ; }
}

inLoop && $0 == "\tdone" { inLoop = 0 ; }

END { printf "%d:%d", splitCount, callCount ; }
