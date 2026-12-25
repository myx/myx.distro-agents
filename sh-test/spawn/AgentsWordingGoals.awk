## AgentsWordingGoals.awk -- per model and scenario, each arm's checks passed per goal, so one goal squeezing out another shows.
## Input: a comparison's checks.tsv (preset, arm, scenario/id, pass|fail; scored runs only). -v armList="<first> <second> ..."
## A goal is a check id without its number (update1, update2 -> update); in a merged scenario, what stands ahead of the
## id's "-" (choir-s1 -> choir). Counts only: whether a difference is noise is said for the whole score, not per goal.
BEGIN { FS = "\t" ; nArm = split( armList, armId, " " ) ; }
NF == 4 {
	split( $3, pathPart, "/" ) ; goalId = pathPart[2]
	if ( index( goalId, "-" ) ) sub( /-[^-]*$/, "", goalId ) ; else sub( /[0-9]+$/, "", goalId )
	blockKey = $1 " " pathPart[1]
	if ( !( blockKey in seenBlock ) ) { seenBlock[blockKey] = 1 ; blockName[++nBlock] = blockKey ; }
	if ( !( ( blockKey, goalId ) in seenGoal ) ) { seenGoal[blockKey, goalId] = 1 ; goalName[blockKey, ++nGoal[blockKey]] = goalId ; }
	ofCount[blockKey, goalId, $2]++ ; if ( $4 == "pass" ) passedCount[blockKey, goalId, $2]++
}
END {
	if ( !nBlock ) exit
	print "GOALS, checks passed / checks scored (a goal is a check id without its number):"
	for ( blockAt = 1 ; blockAt <= nBlock ; blockAt++ ) {
		blockKey = blockName[blockAt]
		print "  " blockKey ":"
		for ( goalAt = 1 ; goalAt <= nGoal[blockKey] ; goalAt++ ) {
			goalId = goalName[blockKey, goalAt]
			printf "    %s:", goalId
			for ( armAt = 1 ; armAt <= nArm ; armAt++ ) printf "  %s %d/%d", armId[armAt], passedCount[blockKey, goalId, armId[armAt]], ofCount[blockKey, goalId, armId[armAt]]
			printf "\n"
		}
	}
}
