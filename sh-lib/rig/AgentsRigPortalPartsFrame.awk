## AgentsRigPortalPartsFrame.awk -- the rows of AgentsRigPortalParts.awk as the frame `parts` of the rig portal: {parts: [{id, name, icon, start, calls, described}]}. `start` is the call that opens the part.
## A part that brings entries for the inbox, blocks for the dashboard or nodes for the directory has `inbox`, `dashboard` or `directory` with the call that gives them.
## `described` has {call, mode, purpose, fields} for each call its project describes, and a field is {name, kind, label, required, options}, with options for a choice alone.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalPartsFrame.awk`.
BEGIN { FS = "\t" ; printf "{\"command\":\"parts\",\"arguments\":{\"parts\":[" ; }
$1 == "part" { partIds[++partCount] = $2 ; partIcons[$2] = $6 ; partNames[$2] = $7 ; }
$1 == "call" { callLists[$2] = callLists[$2] ( callLists[$2] == "" ? "" : "," ) "\"" $3 "\"" ; callModes[$2, $3] = $4 ; if ( ! ( $2 in startCalls ) ) { startCalls[$2] = $3 ; } }
$1 ~ /^(inbox|dashboard|directory)$/ { shownCalls[$2] = shownCalls[$2] ",\"" $1 "\":\"" $3 "\"" ; }
$1 == "about" { aboutRows[$2, ++aboutCounts[$2]] = $0 ; }
$1 == "field" { fieldRows[$2, $3, ++fieldCounts[$2, $3]] = $0 ; }
END {
	for ( partIndex = 1 ; partIndex <= partCount ; partIndex++ ) {
		partId = partIds[partIndex]
		if ( ! ( partId in startCalls ) ) { continue ; }
		printf "%s{\"id\":\"%s\",\"name\":\"", ( emittedCount++ ? "," : "" ), partId ; emitText( partNames[partId] )
		printf "\",\"icon\":\"" ; emitText( partIcons[partId] ) ; printf "\",\"start\":\"%s\"%s,\"calls\":[%s],\"described\":[", startCalls[partId], shownCalls[partId], callLists[partId]
		for ( aboutIndex = 1 ; aboutIndex <= aboutCounts[partId] ; aboutIndex++ ) {
			split( aboutRows[partId, aboutIndex], aboutCells, "\t" )
			printf "%s{\"call\":\"%s\",\"mode\":\"%s\",\"purpose\":\"", ( aboutIndex > 1 ? "," : "" ), aboutCells[3], callModes[partId, aboutCells[3]] ; emitText( aboutCells[4] ) ; printf "\",\"fields\":["
			for ( fieldIndex = 1 ; fieldIndex <= fieldCounts[partId, aboutCells[3]] ; fieldIndex++ ) {
				split( fieldRows[partId, aboutCells[3], fieldIndex], fieldCells, "\t" )
				printf "%s{\"name\":\"%s\",\"kind\":\"%s\",\"label\":\"", ( fieldIndex > 1 ? "," : "" ), fieldCells[4], fieldCells[5] ; emitText( fieldCells[8] )
				printf "\",\"required\":%s", ( fieldCells[6] == "required" ? "true" : "false" )
				optionCount = split( fieldCells[7], optionList, "," )
				for ( optionIndex = 1 ; optionIndex <= optionCount ; optionIndex++ ) { printf "%s\"", ( optionIndex > 1 ? "," : ",\"options\":[" ) ; emitText( optionList[optionIndex] ) ; printf "\"" ; }
				printf "%s}", ( optionCount ? "]" : "" )
			}
			printf "]}"
		}
		printf "]}"
	}
	print "]}}"
}
