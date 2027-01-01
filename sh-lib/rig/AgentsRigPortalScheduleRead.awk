## AgentsRigPortalScheduleRead.awk -- the rows of `--manager-schedule-read` as the frame `schedule-record` of the rig portal: {day, time, zone, next, flags, away, plan, week}.
## `plan` is {start, until, days, weekend}: the work time and the weekend as they are set, each list the names of its days.
## `next` is {what, seconds} or null. A flag is {name, holds, left, by}, one of a member {member, flag, left, by} in `away`: `left` is the seconds to its end, 0 where none is set, and `by` who set it, empty where nobody is known. A day of `week` is {day, hours}, each hour the flags of its cell.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalScheduleRead.awk`.
function secondsLeft( noteText ) { return match( noteText, /[0-9]+ seconds left/ ) ? substr( noteText, RSTART ) + 0 : 0 ; }
## who set the flag of this row, as the row before it says
function setBy( flagName,   byText ) { byText = flagName == byFlag ? byName : "" ; gsub( /["\\]/, "", byText ) ; return ",\"by\":\"" byText "\"" ; }
function dayNames( dayWords,   dayIndex, namesText ) {
	for ( dayIndex = 1 ; dayIndex <= weekCount ; dayIndex++ ) if ( dayWords == "daily" || ( dayWords == "workdays" ? !isDayOf( weekendDays, weekNames[ dayIndex ] ) : isDayOf( dayWords == "weekend" ? weekendDays : dayWords, weekNames[ dayIndex ] ) ) ) namesText = namesText ( namesText == "" ? "" : "," ) "\"" weekNames[ dayIndex ] "\"" ;
	return "[" namesText "]" ;
}
function isDayOf( daysText, dayName ) { return index( "," daysText ",", "," dayName "," ) ; }
BEGIN { FS = "\t" ; weekCount = split( "mon tue wed thu fri sat sun", weekNames, " " ) ; }
$1 == "plan" && $2 == "worktime" { planStart = $3 ; planUntil = $4 ; planDays = $5 ; }
$1 == "plan" && $2 == "weekend" { weekendDays = $3 ; }
$1 == "now" { printf "{\"command\":\"schedule-record\",\"arguments\":{\"day\":\"%s\",\"time\":\"%s\",\"zone\":\"", $3, $4 ; emitText( $5 == "host" ? "" : $5 ) ; printf "\"," ; }
$1 == "flag-by" { byFlag = $2 ; byName = $3 ; }
$1 == "flag" && $2 ~ /:/ { nameAt = index( $2, ":" ) ; awayList = awayList ( awayList == "" ? "" : "," ) "{\"member\":\"" substr( $2, nameAt + 1 ) "\",\"flag\":\"" substr( $2, 1, nameAt - 1 ) "\",\"left\":" secondsLeft( $4 ) setBy( $2 ) "}" ; next ; }
$1 == "flag" && $2 != "vacation" { flagList = flagList ( flagList == "" ? "" : "," ) "{\"name\":\"" $2 "\",\"holds\":" ( $3 == "yes" ? "true" : "false" ) ",\"left\":" secondsLeft( $4 ) setBy( $2 ) "}" ; }
$1 == "switch" { nextData = $2 == "-" ? "null" : "{\"what\":\"" $3 "\",\"seconds\":" ( $2 + 0 ) "}" ; }
$1 == "cell" { weekList = weekList ( $2 == lastDay ? "," : ( lastDay == "" ? "" : "]}," ) "{\"day\":\"" $2 "\",\"hours\":[" ) "\"" ( $4 == "-" ? "" : $4 ) "\"" ; lastDay = $2 ; }
END { print "\"next\":" nextData ",\"flags\":[" flagList "],\"away\":[" awayList "],\"plan\":{\"start\":\"" planStart "\",\"until\":\"" planUntil "\",\"days\":" dayNames( planDays ) ",\"weekend\":" dayNames( weekendDays ) "},\"week\":[" weekList ( lastDay == "" ? "" : "]}" ) "]}}" ; }
