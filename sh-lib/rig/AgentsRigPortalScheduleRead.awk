## AgentsRigPortalScheduleRead.awk -- the rows of `--manager-schedule-read` as the frame `schedule-record` of the rig portal: {day, time, zone, next, flags, away, week}.
## `next` is {what, seconds} or null. A flag is {name, holds, left}, one of a member {member, flag, left} in `away`: `left` is the seconds to its end, 0 where none is set. A day of `week` is {day, hours}, each hour the flags of its cell.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalScheduleRead.awk`.
function secondsLeft( noteText ) { return match( noteText, /[0-9]+ seconds left/ ) ? substr( noteText, RSTART ) + 0 : 0 ; }
BEGIN { FS = "\t" ; }
$1 == "now" { printf "{\"command\":\"schedule-record\",\"arguments\":{\"day\":\"%s\",\"time\":\"%s\",\"zone\":\"", $3, $4 ; emitText( $5 == "host" ? "" : $5 ) ; printf "\"," ; }
$1 == "flag" && $2 ~ /:/ { nameAt = index( $2, ":" ) ; awayList = awayList ( awayList == "" ? "" : "," ) "{\"member\":\"" substr( $2, nameAt + 1 ) "\",\"flag\":\"" substr( $2, 1, nameAt - 1 ) "\",\"left\":" secondsLeft( $4 ) "}" ; next ; }
$1 == "flag" && $2 != "vacation" { flagList = flagList ( flagList == "" ? "" : "," ) "{\"name\":\"" $2 "\",\"holds\":" ( $3 == "yes" ? "true" : "false" ) ",\"left\":" secondsLeft( $4 ) "}" ; }
$1 == "switch" { nextData = $2 == "-" ? "null" : "{\"what\":\"" $3 "\",\"seconds\":" ( $2 + 0 ) "}" ; }
$1 == "cell" { weekList = weekList ( $2 == lastDay ? "," : ( lastDay == "" ? "" : "]}," ) "{\"day\":\"" $2 "\",\"hours\":[" ) "\"" ( $4 == "-" ? "" : $4 ) "\"" ; lastDay = $2 ; }
END { print "\"next\":" nextData ",\"flags\":[" flagList "],\"away\":[" awayList "],\"week\":[" weekList ( lastDay == "" ? "" : "]}" ) "]}}" ; }
