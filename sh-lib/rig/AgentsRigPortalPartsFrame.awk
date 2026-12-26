## AgentsRigPortalPartsFrame.awk -- the rows of AgentsRigPortalParts.awk as the frame `parts` of the rig portal: {parts: [{id, name, icon, start, calls}]}. `start` is the call that opens the part.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalPartsFrame.awk`.
BEGIN { FS = "\t" ; printf "{\"command\":\"parts\",\"arguments\":{\"parts\":[" ; }
$1 == "part" { partIds[++partCount] = $2 ; partIcons[$2] = $6 ; partNames[$2] = $7 ; }
$1 == "call" { callLists[$2] = callLists[$2] ( callLists[$2] == "" ? "" : "," ) "\"" $3 "\"" ; if ( ! ( $2 in startCalls ) ) { startCalls[$2] = $3 ; } }
END {
	for ( partIndex = 1 ; partIndex <= partCount ; partIndex++ ) {
		partId = partIds[partIndex]
		if ( ! ( partId in startCalls ) ) { continue ; }
		printf "%s{\"id\":\"%s\",\"name\":\"", ( emittedCount++ ? "," : "" ), partId ; emitText( partNames[partId] )
		printf "\",\"icon\":\"" ; emitText( partIcons[partId] ) ; printf "\",\"start\":\"%s\",\"calls\":[%s]}", startCalls[partId], callLists[partId]
	}
	print "]}}"
}
