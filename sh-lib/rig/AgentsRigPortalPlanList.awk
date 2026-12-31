## AgentsRigPortalPlanList.awk -- the rows of `--vault-item-list … --with-title` as the frame `plan-names` of the rig portal: {entries}, each {name, title, kind, state, done, total, points}.
## `kind` is `epic` or `plan`. `state` is that of the document, `unknown` where it names none that a plan can have. `points` are its parts with open work, or its open questions.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalPlanList.awk`.
BEGIN { FS = "\t" ; printf "{\"command\":\"plan-names\",\"arguments\":{\"entries\":[" ; }
$1 == "" { next ; }
{
	printf "%s{\"name\":\"", ( planCount++ ? "," : "" ) ; emitText( $1 )
	printf "\",\"title\":\"" ; emitText( $( 7 + $6 ) )
	printf "\",\"kind\":\"%s\",\"state\":\"%s\",\"done\":%d,\"total\":%d,\"points\":[", ( $2 == "planning" ? "plan" : "epic" ), ( $3 ~ /^(preparing|running|done|closed)$/ ? $3 : "unknown" ), $4, $5
	for ( pointAt = 1 ; pointAt <= $6 ; pointAt++ ) { printf "%s\"", ( pointAt > 1 ? "," : "" ) ; emitText( $( 6 + pointAt ) ) ; printf "\"" ; }
	printf "]}"
}
END { print "]}}" ; }
