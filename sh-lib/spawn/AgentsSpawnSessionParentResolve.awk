#!/usr/bin/env awk

# Takes -v newOutcome, -v resolvedStamp and a spawn record. Gives the record with a `resolved-at:` line before its closing `---`, and its `status: spawn-started` line replaced by `status: spawn-` and newOutcome.
NR == 1 { print ; next ; }
$0 == "---" && ! isStamped { print "resolved-at: " resolvedStamp ; print ; isStamped = 1 ; next ; }
$0 == "status: spawn-started" { print "status: spawn-" newOutcome ; next ; }
{ print ; }
