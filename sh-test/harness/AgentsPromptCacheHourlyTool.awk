#!/usr/bin/env awk
## Takes one request body of the harness.
## Prints the name of the tool whose cache marker asks the hour, read in the tools array alone, or no-tools, no-hourly-marker or no-name.
{ bodyText = bodyText $0 ; }
END {
	markText = "\"cache_control\":{\"type\":\"ephemeral\",\"ttl\":\"1h\"}"
	fromAt = index( bodyText, "\"tools\":[" )
	stopAt = index( bodyText, "\"tool_choice\"" )
	if ( fromAt == 0 || stopAt == 0 || stopAt <= fromAt ) { print "no-tools" ; exit ; }
	markAt = index( substr( bodyText, fromAt, stopAt - fromAt ), markText )
	if ( markAt == 0 ) { print "no-hourly-marker" ; exit ; }
	headText = substr( bodyText, fromAt, markAt - 1 )
	nameAt = 0 ; cursorAt = 1
	while ( ( stepAt = index( substr( headText, cursorAt ), "{\"name\":\"" ) ) > 0 ) { nameAt = cursorAt + stepAt - 1 ; cursorAt = nameAt + 1 ; }
	if ( nameAt == 0 ) { print "no-name" ; exit ; }
	restText = substr( headText, nameAt + 9 )
	print substr( restText, 1, index( restText, "\"" ) - 1 )
}
