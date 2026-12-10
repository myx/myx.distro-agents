## How many known-stale threads no source named as a target. Takes two inputs, the targets then the stale ones, one a line. Prints the count, each stale thread once.
NR == FNR { readTargets[$0] = 1 ; next ; }
$0 != "" && ! ( $0 in readTargets ) && ! staleSeen[$0]++ { hitCount++ ; }
END { print hitCount + 0 ; }
