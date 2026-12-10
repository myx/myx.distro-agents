## The files that read a member's own Slack user token and never ask which side it is. Takes the includes; prints their names.
/AgentsToolsConfigOption "\$[A-Za-z]*" --select SLACK_USER_TOKEN/ { readsToken[FILENAME] = 1 ; }
/AgentsToolsCommsOwnSettingsApply/ { asksSide[FILENAME] = 1 ; }
END {
	for ( fileName in readsToken ) {
		if ( fileName in asksSide ) continue
		shortName = fileName
		sub( /.*\//, "", shortName )
		printf "%s ", shortName
	}
}
