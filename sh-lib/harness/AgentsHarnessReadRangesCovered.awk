## Whether the ranges read cover a file whole. Takes `<from> <to> <total>` lines sorted by their first line; prints `covered` where they leave no gap.
{
	if ( $3 > totalLines ) totalLines = $3
	if ( $1 <= reachLine + 1 ) { if ( $2 > reachLine ) reachLine = $2 ; }
	else hasGap = 1
}
END { if ( ! hasGap && totalLines > 0 && reachLine >= totalLines ) print "covered" ; }
