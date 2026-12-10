#!/usr/bin/env awk

# Takes the help .md files of the DistroAgents* tools, then the tool declarations on stdin (`-`), one a line.
# Prints the declarations, each tool's description naming its operations from the syntax lines of its help file.

FILENAME != "-" {
	if ( FNR == 1 ) { fileTool = FILENAME ; sub( /.*\/Help\./, "", fileTool ) ; sub( /\.help\.md$/, "", fileTool ) ; syntaxHead = "📘 syntax: " fileTool ".fn.sh " ; } ;
	if ( index( $0, syntaxHead ) != 1 ) { next ; } ;
	$0 = substr( $0, length( syntaxHead ) + 1 ) ;
	if ( $0 !~ /^--[a-z0-9-]/ || $0 ~ /^--help/ || syntaxSeen[fileTool, $0]++ ) { next ; } ;
	gsub( /\\/, "\\\\" ) ; gsub( /"/, "\\\"" ) ;
	if ( fileTool in toolLists ) { toolLists[fileTool] = toolLists[fileTool] "; " $0 ; } else { toolNames[++toolCount] = fileTool ; toolLists[fileTool] = $0 ; } ;
	next ;
}
{
	for ( toolNo = 1 ; toolNo <= toolCount ; toolNo++ ) {
		toolKey = "\"name\":\"" toolNames[toolNo] "\",\"description\":\"" ;
		keyAt = index( $0, toolKey ) ;
		if ( ! keyAt ) { continue ; } ;
		headText = substr( $0, 1, keyAt + length( toolKey ) - 1 ) ; restText = substr( $0, keyAt + length( toolKey ) ) ;
		opsText = toolLists[toolNames[toolNo]] ; firstOp = opsText ; sub( / .*/, "", firstOp ) ;
		sub( /such as --slack-read/, "such as " firstOp, restText ) ;
		if ( match( restText, /Give the operation with its leading --/ ) ) { restText = substr( restText, 1, RSTART - 1 ) "Its operations, each with its arguments: " opsText ". " substr( restText, RSTART ) ; } ;
		$0 = headText restText ;
	} ;
	print ;
}
