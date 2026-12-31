## AgentsRigPortalChartAsked.awk -- what a person asks of a chart, `arguments.askedFor` of the JSON object on stdin, as lines `<field> TAB <value>`, a line a value. A list with nothing in it gives a line with no value.
## A value with a TAB or an end of line in it is left out. Run as `LC_ALL=C awk -f AgentsHarnessJsonField.awk -f AgentsRigPortalChartAsked.awk`, whose library reads the JSON.
BEGIN { jfLibrary = 1 ; }
{ inputText = inputText ( NR > 1 ? "\n" : "" ) $0 ; }
END {
	if ( jfWalkText( inputText ) != 0 ) { exit 1 ; }
	for ( nodeAt = 1 ; nodeAt <= jfNodeN ; nodeAt++ ) {
		if ( split( jfNodePath[nodeAt], pathParts, "." ) < 3 || pathParts[1] "." pathParts[2] != "arguments.askedFor" ) { continue ; }
		if ( jfNodeType[nodeAt] == "[" ) { listNames[pathParts[3]] = 1 ; }
		if ( jfNodeType[nodeAt] != "s" || jfNodeValue[nodeAt] ~ /[\t\n\r]/ ) { continue ; }
		filledNames[pathParts[3]] = 1
		print pathParts[3] "\t" jfNodeValue[nodeAt]
	}
	for ( listName in listNames ) { if ( !( listName in filledNames ) ) { print listName "\t" ; } }
}
