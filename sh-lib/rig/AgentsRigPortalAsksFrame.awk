## AgentsRigPortalAsksFrame.awk -- the rows of AgentsRigPortalAsksRows.awk, newest first, as the frame `asks` of the rig portal: {items, more}, the page asked for, 50 a page.
## items [{id, kind, title, text, asked, state, answer, answered, by, isSeen}]. ASKS_AFTER in the environment names the ask the page comes after, and exit 3 says no row is that ask.
## Use as `LC_ALL=C awk -f AgentsRigPortalAsksFrame.awk`.
BEGIN {
	FS = "\t"
	afterAsk = ENVIRON["ASKS_AFTER"]
	isPast = ( afterAsk == "" )
}
$1 != "row" { next ; }
$2 == afterAsk { isPast = 1 ; next ; }
! isPast { next ; }
shownTotal == 50 { hasMore = 1 ; next ; }
{ shownRows[++shownTotal] = $0 ; }
END {
	if ( ! isPast ) { exit 3 ; }
	split( "id kind title text asked state answer answered by", itemNames, " " )
	printf "{\"command\":\"asks\",\"arguments\":{\"items\":["
	for ( rowAt = 1 ; rowAt <= shownTotal ; rowAt++ ) {
		split( shownRows[rowAt], rowFields, "\t" )
		printf "%s{", ( rowAt > 1 ? "," : "" )
		## the fields stand in the rows as JSON has them
		for ( nameAt = 1 ; nameAt <= 9 ; nameAt++ ) { printf "%s\"%s\":\"%s\"", ( nameAt > 1 ? "," : "" ), itemNames[nameAt], rowFields[nameAt + 1] ; }
		printf ",\"isSeen\":%s}", ( rowFields[11] == "yes" ? "true" : "false" )
	}
	printf "],\"more\":%s}}\n", ( hasMore ? "true" : "false" )
}
