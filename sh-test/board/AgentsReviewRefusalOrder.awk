## For AgentsReviewFlowCheck: whether the claim-checked refusal says what was wrong, then the working call, then
## where an unchecked claim goes, in that order along its line: the three are compared by their position in
## the line that holds them. Takes: the refusal's output. Gives: 1 or 0.
{
	if ( ! wrongAt ) { wrongAt = index($0, "has no --claim-checked line") ; }
	if ( ! callAt ) { callAt = index($0, "--accept-review --team-member magic-coordinator dispatch-20261008T1800Z-ck1 --claim-checked") ; }
	if ( ! backAt ) { backAt = index($0, "returned with --return-review") ; }
}
END { print ( wrongAt > 0 && callAt > wrongAt && backAt > callAt ) ; }
