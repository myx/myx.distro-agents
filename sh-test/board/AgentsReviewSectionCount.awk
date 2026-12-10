## For AgentsReviewFlowCheck: the lines of one section of an input scan that match a pattern.
## Takes: wantHead (the section's heading line) and wantLine (a pattern). Gives: their count.
$0 == wantHead { inSection = 1 ; next ; }
inSection && /^## / { exit ; }
inSection && $0 ~ wantLine { hitCount++ ; }
END { printf "%d", hitCount ; }
