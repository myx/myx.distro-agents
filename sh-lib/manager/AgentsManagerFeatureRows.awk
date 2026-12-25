## Takes one feature's check as `<key>: <value>` lines, -v featureName and -v commandPrefix (the part command the install, update and uninstall words follow);
## gives the rows of AgentsToolsManagerFeatureRows: a `feature` row, then a `part` row for each engine and each part the check names.
function normState( stateText ) {
	if ( stateText == "installed" ) { return "installed" ; }
	if ( stateText == "not installed" ) { return "not-installed" ; }
	if ( stateText == "broken" ) { return "broken" ; }
	if ( stateText == "not supported here" ) { return "unsupported" ; }
	return "broken"
}
function fieldText( cellText ) { gsub( /[ \t]+/, "_", cellText ) ; return ( cellText == "" ) ? "-" : cellText ; }
## the three commands of a row by its state: an install of what is not there, an update of what is there or broken (its install again), an uninstall of what is there or broken
function commandRow( stateName, partName,   targetText ) {
	targetText = featureName " " partName
	if ( stateName == "not-installed" ) { return commandPrefix " install " targetText "\t-\t-" ; }
	if ( stateName == "installed" || stateName == "broken" ) { return "-\t" commandPrefix " update " targetText "\t" commandPrefix " uninstall " targetText ; }
	return "-\t-\t-"
}
{
	colonIndex = index( $0, ": " )
	if ( colonIndex == 0 ) { next ; }
	keyName = substr( $0, 1, colonIndex - 1 ) ; valueText = substr( $0, colonIndex + 2 )
	## The state is the first line whose value is a state word, wherever the check puts it (THE STATE LINE, above).
	lineCount++
	if ( firstValue == "" && ( valueText == "installed" || valueText == "not installed" || valueText == "broken" || valueText == "not supported here" ) ) { firstValue = valueText ; next ; }
	valueMap[keyName] = valueText
	if ( keyName ~ /^part\..*\.part$/ ) { partId = substr( keyName, 6, length( keyName ) - 10 ) ; partIds[++partCount] = partId ; }
	if ( keyName ~ /^engine\.[a-z]+\.state$/ ) {
		engineName = substr( keyName, 8, length( keyName ) - 13 )
		if ( !( engineName in engineStates ) ) { engineIds[++engineCount] = engineName ; }
		engineStates[engineName] = valueText
		next
	}
	if ( keyName ~ /^engine\.[a-z]+\.path$/ ) { enginePaths[substr( keyName, 8, length( keyName ) - 12 )] = valueText ; next ; }
	if ( keyName ~ /^detail/ || keyName == "profile" || keyName == "platform" || keyName == "home" || keyName == "versions" || keyName == "model" || keyName == "why" || keyName == "query" || keyName == "host.profile" || keyName == "host.os" ) { detailText = detailText ( detailText == "" ? "" : "; " ) keyName "=" valueText ; }
}
END {
	if ( lineCount == 0 ) { firstValue = "broken" ; detailText = "the check printed nothing" ; }
	else if ( firstValue == "" ) { firstValue = "broken" ; detailText = detailText ( detailText == "" ? "" : "; " ) "the check named no state" ; }
	stateName = normState( firstValue )
	diskBytes = "-" ; memoryBytes = "-" ; runningText = "-"
	if ( ( "disk_bytes" in valueMap ) ) { diskBytes = valueMap["disk_bytes"] ; }
	if ( ( "size" in valueMap ) ) { sizeText = valueMap["size"] ; sub( / MB$/, "", sizeText ) ; if ( sizeText ~ /^[0-9]+$/ ) { diskBytes = sizeText * 1048576 ; } ; }
	if ( partCount > 0 ) {
		runningText = "no" ; memoryBytes = 0
		for ( rowIndex = 1 ; rowIndex <= partCount ; rowIndex++ ) { if ( valueMap["part." partIds[rowIndex] ".running"] == "yes" ) { runningText = "yes" ; memoryBytes += valueMap["part." partIds[rowIndex] ".memory_bytes"] ; } ; }
		if ( runningText == "no" ) { memoryBytes = "-" ; }
		printf "feature\t%s\t-\t%s\t%s\t%s\t%s\t-\t-\t-\t%s\n", featureName, stateName, diskBytes, memoryBytes, runningText, fieldText( detailText )
		for ( rowIndex = 1 ; rowIndex <= engineCount ; rowIndex++ ) {
			engineName = engineIds[rowIndex]
			engineState = ( engineStates[engineName] == "running" || engineStates[engineName] == "stopped" ) ? "installed" : ( engineStates[engineName] == "absent" ? "not-installed" : "broken" )
			engineDetail = "part=engine"
			if ( enginePaths[engineName] != "" && enginePaths[engineName] != "none" ) { engineDetail = engineDetail "; path=" enginePaths[engineName] ; }
			printf "part\t%s\t%s\t%s\t-\t-\t%s\t%s\t%s\n", featureName, engineName "-engine", engineState, ( engineStates[engineName] == "running" ? "yes" : "no" ), commandRow( engineState, engineName "-engine" ), fieldText( engineDetail )
		}
		for ( rowIndex = 1 ; rowIndex <= partCount ; rowIndex++ ) {
			partId = partIds[rowIndex] ; partState = normState( valueMap["part." partId ".state"] )
			partDetail = "part=" valueMap["part." partId ".part"] ( ( "part." partId ".why" ) in valueMap ? "; why=" valueMap["part." partId ".why"] : "" )
			printf "part\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", featureName, partId, partState, valueMap["part." partId ".disk_bytes"], valueMap["part." partId ".memory_bytes"], valueMap["part." partId ".running"], commandRow( partState, partId ), fieldText( partDetail )
		}
	} else {
		## a feature of one part, itself: its commands are on its row, and its part is named for the feature
		partName = featureName ; sub( /^setup\.feature-/, "", partName )
		printf "feature\t%s\t-\t%s\t%s\t%s\t%s\t%s\t%s\n", featureName, stateName, diskBytes, memoryBytes, runningText, ( lineCount == 0 ) ? "-\t-\t-" : commandRow( stateName, partName ), fieldText( detailText )
	}
}
