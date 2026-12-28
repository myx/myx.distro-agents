## AgentsContactsProjectRows.awk -- what one limited project declares, for its owner to approve. Reads the file of the rows kept at the approval, or /dev/null, then each declared access file and `part.list`.
## PROJECT_KEPT names the first file. PROJECT_PARTS holds `<part.list> <part id>` a line, a TAB between.
## Gives `<new|kept|gone> <row>`, a TAB between the fields, each row once: `feature <id> <tier, everyone or nobody> <giver> <title> <purpose>`, `keyword <keyword> <kind> <one or many> <giver> <title>`,
## `role <id> <title|meta|requires|provides|without> <text>`, `part <id> <name> <minimum tier>` and `call <part> <call> <read|write> <tier or feature> <title>`.
function takeRow( rowText ) {
	if ( rowText in seenRows ) { return ; }
	seenRows[rowText] ; allRows[++rowCount] = rowText
}
BEGIN {
	FS = "\t"
	partCount = split( ENVIRON["PROJECT_PARTS"], partLines, "\n" )
	for ( partAt = 1 ; partAt <= partCount ; partAt++ ) {
		split( partLines[partAt], partFields, "\t" ) ; partIds[partFields[1]] = partFields[2]
	}
}
## the text is shown on a terminal, so a project sends no escape of its own there
{ gsub( /[\001-\010\012-\037\177]/, "" ) ; }
FILENAME == ENVIRON["PROJECT_KEPT"] { keptRows[$0] ; keptOrder[++keptCount] = $0 ; next ; }
$1 == "feature" { takeRow( "feature\t" $2 "\t" $3 "\t" $4 "\t" $5 "\t" $6 ) ; next ; }
FILENAME in partIds {
	partId = partIds[FILENAME]
	if ( $1 == "part" ) { takeRow( "part\t" partId "\t" $2 "\t" $4 ) ; }
	if ( $1 == "call" ) { takeRow( "call\t" partId "\t" $2 "\t" $3 "\t" $4 ) ; callKeys["call\t" partId "\t" $2 "\t" $3 "\t" $4] = partId "\t" $2 ; }
	if ( $1 == "about" ) { callTitles[partId "\t" $2] = $3 ; }
	next
}
$1 == "keyword" { takeRow( "keyword\t" $2 "\t" $3 "\t" $4 "\t" $5 "\t" $6 ) ; }
$1 ~ /^role:/ { takeRow( "role\t" substr( $1, 6 ) "\t" $2 "\t" $3 ) ; }
END {
	for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) {
		## the title of a call stands in a row below it
		shownRow = allRows[rowAt] ( allRows[rowAt] in callKeys ? "\t" callTitles[callKeys[allRows[rowAt]]] : "" )
		shownRows[shownRow]
		print ( shownRow in keptRows ? "kept" : "new" ) "\t" shownRow
	}
	for ( rowAt = 1 ; rowAt <= keptCount ; rowAt++ ) {
		if ( ! ( keptOrder[rowAt] in shownRows ) ) { print "gone\t" keptOrder[rowAt] ; }
	}
}
