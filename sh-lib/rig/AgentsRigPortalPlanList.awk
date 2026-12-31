## AgentsRigPortalPlanList.awk -- the rows of the vault list, of a planning folder and of an inbox list as the frame `plan-names` of the rig portal: {entries}, each {name, title, kind, state, done, total, points}.
## `kind` is `epic`, `plan`, `proposal`, `backlog`, `sketch` or `goal`, a note the daily or the grooming keeps. `state` is that of the document, `unknown` where it names none that a plan can have. `points` are its parts with open work, or its open questions.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalPlanList.awk`.
BEGIN { FS = "\t" ; printf "{\"command\":\"plan-names\",\"arguments\":{\"entries\":[" ; }
$1 == "" { next ; }
## a row of an inbox has the state of the item first, then its name and its type
$3 == "note" {
	if ( $2 !~ /-(daily|grooming)-state-and-lock\.md$/ ) { next ; }
	$0 = $2 "\tgoal\tunknown\t0\t0\t0\t" ( $6 == "-" ? "" : $6 )
}
{
	printf "%s{\"name\":\"", ( planCount++ ? "," : "" ) ; emitText( $1 )
	printf "\",\"title\":\"" ; emitText( $( 7 + $6 ) )
	printf "\",\"kind\":\"%s\",\"state\":\"%s\",\"done\":%d,\"total\":%d,\"points\":[", ( $2 == "planning" ? "plan" : $2 == "epic-blueprint" ? "epic" : $2 ), ( $3 ~ /^(preparing|running|done|closed)$/ ? $3 : "unknown" ), $4, $5
	for ( pointAt = 1 ; pointAt <= $6 ; pointAt++ ) { printf "%s\"", ( pointAt > 1 ? "," : "" ) ; emitText( $( 6 + pointAt ) ) ; printf "\"" ; }
	printf "]}"
}
END { print "]}}" ; }
