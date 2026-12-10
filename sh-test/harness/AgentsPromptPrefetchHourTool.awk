## The name of the tool the hourly cache marker of the tools array follows. Takes a request body; prints the name, or `no-tools`, `no-hourly-marker`, `no-name`.
{ bodyText = bodyText $0 ; }
END {
	hourMark = "\"cache_control\":{\"type\":\"ephemeral\",\"ttl\":\"1h\"}"
	toolsFrom = index( bodyText, "\"tools\":[" )
	toolsStop = index( bodyText, "\"tool_choice\"" )
	if ( toolsFrom == 0 || toolsStop == 0 || toolsStop <= toolsFrom ) { print "no-tools" ; exit ; }
	markAt = index( substr( bodyText, toolsFrom, toolsStop - toolsFrom ), hourMark )
	if ( markAt == 0 ) { print "no-hourly-marker" ; exit ; }
	headText = substr( bodyText, toolsFrom, markAt - 1 )
	nameAt = 0 ; scanAt = 1
	while ( ( nextStep = index( substr( headText, scanAt ), "{\"name\":\"" ) ) > 0 ) { nameAt = scanAt + nextStep - 1 ; scanAt = nameAt + 1 ; }
	if ( nameAt == 0 ) { print "no-name" ; exit ; }
	restText = substr( headText, nameAt + 9 )
	print substr( restText, 1, index( restText, "\"" ) - 1 )
}
