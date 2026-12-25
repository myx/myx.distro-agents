## AgentsWordingGoals.awk -- per model and scenario, each arm's checks passed per goal, so one goal squeezing out another shows.
## Input: a comparison's checks.tsv (preset, arm, scenario/id, pass|fail; scored runs only). -v arms="<first> <second> ..."
## A goal is a check id without its number (update1, update2 -> update); in a merged scenario, what stands ahead of the
## id's "-" (choir-s1 -> choir). Counts only: whether a difference is noise is said for the whole score, not per goal.
BEGIN { FS = "\t" ; nArm = split( arms, arm, " " ) ; }
NF == 4 {
	split( $3, part, "/" ) ; goal = part[2]
	if ( index( goal, "-" ) ) sub( /-[^-]*$/, "", goal ) ; else sub( /[0-9]+$/, "", goal )
	block = $1 " " part[1]
	if ( !( block in seenBlock ) ) { seenBlock[block] = 1 ; blockName[++nBlock] = block ; }
	if ( !( ( block, goal ) in seenGoal ) ) { seenGoal[block, goal] = 1 ; goalName[block, ++nGoal[block]] = goal ; }
	of[block, goal, $2]++ ; if ( $4 == "pass" ) passed[block, goal, $2]++
}
END {
	if ( !nBlock ) exit
	print "GOALS, checks passed / checks scored (a goal is a check id without its number):"
	for ( b = 1 ; b <= nBlock ; b++ ) {
		block = blockName[b]
		print "  " block ":"
		for ( g = 1 ; g <= nGoal[block] ; g++ ) {
			goal = goalName[block, g]
			printf "    %s:", goal
			for ( a = 1 ; a <= nArm ; a++ ) printf "  %s %d/%d", arm[a], passed[block, goal, arm[a]], of[block, goal, arm[a]]
			printf "\n"
		}
	}
}
