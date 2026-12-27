## AgentsRigPortalChatModel.awk -- the installed chat model that takes the least memory, by its id. Nothing where the rig has none.
## Takes the check of the local AI feature in its `key: value` form (MDCI_CHECK_PARSE=1). Use as `awk -F ': ' -f AgentsRigPortalChatModel.awk`.
/^part\./ {
	## the id of a model holds dots of its own, so the field is what follows the last one
	partField = $1 ; sub( /^.*\./, "", partField )
	partName = substr( $1, 6, length( $1 ) - length( partField ) - 6 )
	partValues[partName, partField] = $2
	partNames[partName] = 1
}
END {
	for ( partName in partNames ) {
		if ( partValues[partName, "part"] != "chat" || partValues[partName, "state"] != "installed" ) { continue ; }
		partMemory = partValues[partName, "memory_bytes"] + 0
		if ( leastName == "" || partMemory < leastMemory ) { leastName = partName ; leastMemory = partMemory ; }
	}
	if ( leastName != "" ) { print leastName ; }
}
