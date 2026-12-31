## AgentsRigPortalRoutineList.awk -- the rows of `--manager-routine-list` as the frame `routine-names` of the rig portal: {entries}, each {name, title, member, state, together, runsAt, reason}.
## `state` is `ready` (it names who runs it), `members` (a start picks who runs it) or `closed` (it cannot be started, and `reason` says why). `together` is true for members in one session.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalRoutineList.awk`.
## The list gives the whitespace of a field as `_` and an empty field as `-`.
function plainField( fieldText ) { gsub( /_/, " ", fieldText ) ; return ( fieldText == "-" ? "" : fieldText ) ; }
BEGIN { FS = "\t" ; printf "{\"command\":\"routine-names\",\"arguments\":{\"entries\":[" ; }
$1 == "routine" {
	stateName = ( $4 == "startable" ? "ready" : ( $4 == "not-startable" && $10 == "members" ? "members" : "closed" ) )
	printf "%s{\"name\":\"", ( routineCount++ ? "," : "" ) ; emitText( $2 )
	printf "\",\"title\":\"" ; emitText( plainField( $8 ) )
	printf "\",\"member\":\"" ; emitText( $3 )
	printf "\",\"state\":\"%s\",\"together\":%s,\"runsAt\":\"", stateName, ( $6 == "coworking" ? "true" : "false" ) ; emitText( plainField( $14 ) )
	printf "\",\"reason\":\"" ; if ( stateName == "closed" ) { emitText( plainField( $9 ) ) ; }
	printf "\"}"
}
END { print "]}}" ; }
