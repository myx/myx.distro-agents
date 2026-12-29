## AgentsRigPortalKeywordPlan.awk -- the rows of `--access-change` as the frame `keyword-plan` of the rig portal: {id, keyword, act, changes: [{kind, id, before, after, title, purpose}]}.
## PLAN_ID, PLAN_KEYWORD and PLAN_ACT in the environment are what was asked for. Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalKeywordPlan.awk`.
function emitField( fieldName, fieldText ) { printf "\"%s\":\"", fieldName ; emitText( fieldText ) ; printf "\"" ; }
BEGIN {
	FS = "\t"
	fieldCount = split( "kind id before after title purpose", fieldNames, " " )
	printf "{\"command\":\"keyword-plan\",\"arguments\":{" ; emitField( "id", ENVIRON["PLAN_ID"] ) ; printf "," ; emitField( "keyword", ENVIRON["PLAN_KEYWORD"] ) ; printf "," ; emitField( "act", ENVIRON["PLAN_ACT"] ) ; printf ",\"changes\":["
}
$1 == "change" {
	printf ( changeCount++ ? ",{" : "{" )
	for ( fieldAt = 1 ; fieldAt <= fieldCount ; fieldAt++ ) { if ( fieldAt > 1 ) { printf "," ; } emitField( fieldNames[fieldAt], $( fieldAt + 1 ) ) ; }
	printf "}"
}
END { print "]}}" ; }
