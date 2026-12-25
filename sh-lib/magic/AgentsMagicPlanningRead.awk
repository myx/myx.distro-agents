## Takes one planning record and -v wantWave, wantTask, opName and planShown; reads its `## The order` section. Gives a WAVE row for each wave and a TAB row for each task,
## with a FAULT row on stderr for each bad route or missing owner; with wantTask, that task's block whole. A record with no `## The order` section, and a wave or a task that is
## not there, end at 1 with the reason named; a record holding neither a wave nor a task ends at 3, for the caller to print the whole record in its place.
function fieldOr( fieldName ) { return ( ( fieldName in taskField ) && taskField[fieldName] != "" ) ? taskField[fieldName] : "-" ; }
function taskFlush() {
	if ( taskId == "" ) { return ; }
	if ( wantTask == "" && ( wantWave == "" || waveNo == wantWave ) ) {
		if ( taskField["route"] != "duty" && taskField["route"] != "session" && taskField["route"] != "plain-agent" ) { printf "FAULT\t%s\troute\t%s\n", taskId, fieldOr( "route" ) > "/dev/stderr" ; faultSeen = 1 ; }
		if ( fieldOr( "owner" ) == "-" ) { printf "FAULT\t%s\towner\t-\n", taskId > "/dev/stderr" ; faultSeen = 1 ; }
		printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", taskId, taskTitle, fieldOr( "route" ), fieldOr( "cli-preset" ), fieldOr( "effort" ), fieldOr( "model-tier" ), fieldOr( "thinking" ), fieldOr( "owner" ), fieldOr( "review-by" ), fieldOr( "blocked-by" )
		rowsSeen = 1
	}
	taskId = "" ; split( "", taskField ) ;
}
/^## / { taskFlush() ; taskShown = 0 ; inOrder = ( $0 == "## The order" ) ; if ( inOrder ) orderSeen = 1 ; next ; }
!inOrder { next ; }
/^### Wave [0-9]+:/ { taskFlush() ; taskShown = 0 ; waveNo = $3 ; sub( /:$/, "", waveNo ) ; waveTitle = $0 ; sub( /^### Wave [0-9]+: */, "", waveTitle ) ; if ( wantWave == waveNo ) waveFound = 1 ; if ( wantTask == "" && ( wantWave == "" || waveNo == wantWave ) ) { printf "WAVE\t%s\t%s\n", waveNo, waveTitle ; rowsSeen = 1 ; } ; next ; }
/^#### T[0-9]+ - / { taskFlush() ; taskId = $2 ; taskTitle = $0 ; sub( /^#### T[0-9]+ - /, "", taskTitle ) ; inFields = 1 ; taskShown = ( taskId == wantTask ) ; if ( taskShown ) { taskFound = 1 ; } ; }
/^#/ && !/^#### T[0-9]+ - / { taskFlush() ; taskShown = 0 ; next ; }
taskId != "" && inFields && /^- [a-z-]+: / { fieldName = $2 ; sub( /:$/, "", fieldName ) ; fieldValue = $0 ; sub( /^- [a-z-]+: */, "", fieldValue ) ; taskField[fieldName] = fieldValue ; }
taskId != "" && inFields && NF && !/^- / && !/^#/ { inFields = 0 ; }
taskShown { print ; }
END {
	taskFlush()
	if ( wantTask != "" && !taskFound ) { printf "⛔ ERROR: %s: no task %s under ## The order\n", opName, wantTask > "/dev/stderr" ; exit 1 ; }
	if ( wantWave != "" && !waveFound ) { printf "⛔ ERROR: %s: no wave %s under ## The order\n", opName, wantWave > "/dev/stderr" ; exit 1 ; }
	if ( !orderSeen ) { printf "⛔ ERROR: %s: %s has no ## The order section, so it holds no task to read\n", opName, planShown > "/dev/stderr" ; exit 1 ; }
	if ( !rowsSeen && wantTask == "" && wantWave == "" ) { exit 3 ; }
	exit ( faultSeen ? 1 : 0 )
}
