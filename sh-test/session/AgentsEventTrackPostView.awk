## For AgentsEventTrackPostCheck: run with the harness's AgentsHarnessJsonField.awk ahead of it.
## Takes: a blocks or payload JSON, viewMode=flat or none. Gives: path=value lines, or `BOX <title> | <subtitle>`
## and its lines; NOT-JSON and rc 1 where it does not parse.
BEGIN { jfLibrary = 1 ; }
{ docText = docText ( NR > 1 ? "\n" : "" ) $0 ; }
function printBoxHead() { if ( inBox && ! boxHeaded ) { print "BOX " boxTitle ( boxSubtitle != "" ? " | " boxSubtitle : "" ) ; boxHeaded = 1 ; } ; }
END {
	if ( jfWalkText( docText ) != 0 ) { print "NOT-JSON" ; exit 1 ; }
	rootPrefix = ( jfRootChar == "[" ) ? "blocks" : ""
	for ( nodeNo = 1 ; nodeNo <= jfNodeN ; nodeNo++ ) {
		nodePath = rootPrefix jfNodePath[nodeNo] ; nodeType = jfNodeType[nodeNo] ; nodeValue = jfNodeValue[nodeNo]
		if ( viewMode == "flat" ) { gsub( /\n/, "\\n", nodeValue ) ; print nodePath "=" ( nodeType == "{" || nodeType == "[" ? nodeType : "" ) nodeValue ; continue ; }
		if ( nodePath ~ /^blocks\.[0-9]+\.type$/ ) { inBox = ( nodeValue == "container" ) ; boxHeaded = 0 ; boxTitle = "" ; boxSubtitle = "" ; pendingText = "" ; codeStyle = 0 ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.rich_text_title\.elements\.0\.elements\.[0-9]+\.name$/ ) { boxTitle = boxTitle "[" nodeValue "]" ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.rich_text_title\.elements\.0\.elements\.[0-9]+\.text$/ ) { pendingText = nodeValue ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.rich_text_title\.elements\.0\.elements\.[0-9]+\.style\.code$/ ) { codeStyle = 1 ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.rich_text_title\.elements\.0\.elements\.[0-9]+$/ ) { boxTitle = boxTitle ( codeStyle ? "`" pendingText "`" : pendingText ) ; pendingText = "" ; codeStyle = 0 ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.subtitle\.text$/ ) { boxSubtitle = nodeValue ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.child_blocks\.[0-9]+\.text\.text$/ ) { printBoxHead() ; print nodeValue ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.child_blocks\.[0-9]+\.elements\.[0-9]+\.text$/ ) { printBoxHead() ; print "~ " nodeValue ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.text\.text$/ ) { print nodeValue ; }
		else if ( nodePath ~ /^blocks\.[0-9]+\.elements\.[0-9]+\.text$/ ) { print "~ " nodeValue ; }
	}
}
