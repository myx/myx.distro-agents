## AgentsRigPortalRoutineRead.awk -- one routine as the frame `routine-text` of the rig portal: {name, places, text}, the text without the fields at its head and the blank lines after them.
## A place is {side, entry, how, members}: `side` is `executors` or `participants`, `how` is choose, all, named, present or none, as `--manager-routine-slots` gives it.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalRoutineRead.awk`, with ROUTINE_NAME and the rows ROUTINE_PLACES in the environment.
BEGIN {
	printf "{\"command\":\"routine-text\",\"arguments\":{\"name\":\"" ; emitText( ENVIRON["ROUTINE_NAME"] ) ; printf "\",\"places\":["
	rowCount = split( ENVIRON["ROUTINE_PLACES"], placeRows, "\n" )
	for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) {
		fieldCount = split( placeRows[rowAt], placeFields, "\t" )
		if ( placeFields[1] != "slot" ) { continue ; }
		printf "%s{\"side\":\"%s\",\"entry\":\"", ( placeCount++ ? "," : "" ), placeFields[2] ; emitText( placeFields[3] )
		printf "\",\"how\":\"%s\",\"members\":[", placeFields[4]
		for ( fieldAt = 5 ; fieldAt <= fieldCount ; fieldAt++ ) { printf "%s\"", ( fieldAt > 5 ? "," : "" ) ; emitText( placeFields[fieldAt] ) ; printf "\"" ; }
		printf "]}"
	}
	printf "],\"text\":\""
}
NR == 1 && $0 == "---" { inHead = 1 ; next ; }
inHead { if ( $0 == "---" ) { inHead = 0 ; } next ; }
! lineCount && $0 == "" { next ; }
{ if ( lineCount++ ) { printf "\\n" ; } emitText( $0 ) ; }
END { print "\"}}" ; }
