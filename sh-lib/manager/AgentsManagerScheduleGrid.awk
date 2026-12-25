# AgentsManagerScheduleGrid.awk -- the week grid of --manager-schedule-read: one row for each weekday and hour,
# `cell<TAB><weekday><TAB><hour 00-23><TAB><flags, comma-separated, or ->`. Reads nothing from a file; every value
# comes in through ENVIRON, never -v (MAGIC.md): SCH_WORKTIME (`<start> <until> <days>`), SCH_WEEKEND (a days list),
# SCH_EPOCH (now), SCH_OFFSET (the zone's offset in seconds), SCH_TODAY (0-6, sunday first), and the overrides as the
# settings hold them -- SCH_HOLIDAYS, SCH_EMERGENCY, SCH_OVERTIME, SCH_LEARNING, SCH_SUPERVISED: `on`, `until <epoch>`, or empty.
# A cell holds `worktime` where the hour overlaps the planned worktime of that weekday (and no holiday holds in it),
# `weekend` where the weekday is a weekend day, and an override's name where that override holds at some time of the
# hour that has not passed yet.

function timeSeconds( clockText ) {
	if ( clockText !~ /^([01][0-9]|2[0-3]):[0-5][0-9]$/ ) return -1
	return substr( clockText, 1, 2 ) * 3600 + substr( clockText, 4, 2 ) * 60
}

function dayIn( dayList, dayName,    dayParts, dayCount, weekdayAt, inWeekend ) {
	if ( dayList == "daily" ) return 1
	if ( dayList == "workdays" || dayList == "weekend" ) {
		inWeekend = ( "," weekendDays "," ) ~ ( "," dayName "," )
		return dayList == "weekend" ? inWeekend : ! inWeekend
	}
	return ( "," dayList "," ) ~ ( "," dayName "," )
}

# Whether an override holds at some time in [fromEpoch, toEpoch): `on` always, `until E` while E is later than fromEpoch.
function holdsAt( overrideSetting, fromEpoch, toEpoch,    untilEpoch ) {
	if ( overrideSetting == "on" ) return 1
	if ( overrideSetting ~ /^until [0-9]+$/ ) { untilEpoch = substr( overrideSetting, 7 ) + 0 ; return untilEpoch > fromEpoch ; }
	return 0
}

BEGIN {
	split( "sun mon tue wed thu fri sat", dayNames, " " )
	split( "mon tue wed thu fri sat sun", dayOrder, " " )
	split( ENVIRON["SCH_WORKTIME"], workParts, " " )
	workStart = timeSeconds( workParts[1] ) ; workUntil = timeSeconds( workParts[2] ) ; workDays = workParts[3]
	weekendDays = ENVIRON["SCH_WEEKEND"]
	nowEpoch = ENVIRON["SCH_EPOCH"] + 0 ; zoneOffset = ENVIRON["SCH_OFFSET"] + 0 ; todayNumber = ENVIRON["SCH_TODAY"] + 0
	todayStart = int( ( nowEpoch + zoneOffset ) / 86400 ) * 86400 - zoneOffset
	for ( weekdayAt = 1 ; weekdayAt <= 7 ; weekdayAt++ ) {
		dayName = dayOrder[weekdayAt]
		for ( dayNumber = 0 ; dayNumber < 7 ; dayNumber++ ) if ( dayNames[dayNumber + 1] == dayName ) break
		dayStart = todayStart + ( ( dayNumber - todayNumber + 7 ) % 7 ) * 86400
		for ( hourIndex = 0 ; hourIndex < 24 ; hourIndex++ ) {
			fromEpoch = dayStart + hourIndex * 3600 ; toEpoch = fromEpoch + 3600
			flagList = ""
			heldFlag = ( toEpoch > nowEpoch ) ? 1 : 0
			if ( heldFlag && holdsAt( ENVIRON["SCH_HOLIDAYS"], fromEpoch, toEpoch ) ) flagList = flagList ",holidays"
			if ( workStart >= 0 && workUntil >= 0 && dayIn( workDays, dayName ) && workStart < ( hourIndex + 1 ) * 3600 && workUntil > hourIndex * 3600 && flagList !~ /holidays/ ) flagList = flagList ",worktime"
			if ( ( "," weekendDays "," ) ~ ( "," dayName "," ) ) flagList = flagList ",weekend"
			if ( heldFlag && holdsAt( ENVIRON["SCH_EMERGENCY"], fromEpoch, toEpoch ) ) flagList = flagList ",emergency"
			if ( heldFlag && holdsAt( ENVIRON["SCH_OVERTIME"], fromEpoch, toEpoch ) ) flagList = flagList ",overtime"
			if ( heldFlag && ENVIRON["SCH_LEARNING"] == "on" ) flagList = flagList ",learning"
			if ( heldFlag && ENVIRON["SCH_SUPERVISED"] == "on" ) flagList = flagList ",supervised"
			printf "cell\t%s\t%02d\t%s\n", dayName, hourIndex, ( flagList == "" ? "-" : substr( flagList, 2 ) )
		}
	}
}
