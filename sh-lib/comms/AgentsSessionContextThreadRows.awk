## The thread targets one source's discovery found, as rows of its threads file. Takes the lines of AgentsSlackHistoryThreadTargets.awk,
## `<target> [<latest-reply>]` or `stale <target>`, with `-v stalePath` and `-v srcIndex`. Prints `srcIndex<TAB>target[<TAB>latest]`; writes each known-stale target to stalePath.
$1 == "stale" { print $2 > stalePath ; next ; }
NF >= 2 { print srcIndex "\t" $1 "\t" $2 ; next ; }
NF { print srcIndex "\t" $1 ; }
