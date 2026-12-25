#!/usr/bin/env awk

# Takes the environment APPLY_CHANGED (the list of changed files) and paths one a line. Gives each path that is not empty, not in that list, and not given before.
BEGIN { stageFile = ENVIRON["APPLY_CHANGED"] ; while ( ( getline stageRow < stageFile ) > 0 ) { stageLine[stageRow] = 1 ; } ; }
NF && ! ( $0 in stageLine ) && ! scratchDup[$0]++ { print $0 ; }
