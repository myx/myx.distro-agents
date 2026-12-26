## AgentsRigRowsTable.awk -- the rows an operation prints, with a TAB between the fields, as a `table` block of the rig portal. The first field is the word of a row: another line is passed over, and the word is dropped.
## The environment gives TABLE_TITLE, TABLE_ROW, the word, and TABLE_COLUMNS, `<label>=<text|number>` each with a `;` between, a label shown with a capital. No row gives a `message` block.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigRowsTable.awk`.
BEGIN { FS = "\t" ; columnCount = split( ENVIRON["TABLE_COLUMNS"], columnList, ";" ) ; }
$1 != ENVIRON["TABLE_ROW"] { next ; }
{
	if ( ! rowCount++ ) {
		printf "{\"kind\":\"table\",\"title\":\"" ; emitText( ENVIRON["TABLE_TITLE"] ) ; printf "\",\"columns\":["
		for ( columnIndex = 1 ; columnIndex <= columnCount ; columnIndex++ ) {
			split( columnList[columnIndex], columnPair, "=" ) ; columnKinds[columnIndex] = columnPair[2]
			printf "%s{\"label\":\"", ( columnIndex > 1 ? "," : "" ) ; emitText( toupper( substr( columnPair[1], 1, 1 ) ) substr( columnPair[1], 2 ) ) ; printf "\",\"kind\":\"%s\"}", columnPair[2]
		}
		printf "],\"rows\":["
	}
	printf "%s[", ( rowCount > 1 ? "," : "" )
	for ( columnIndex = 1 ; columnIndex <= columnCount ; columnIndex++ ) {
		cellText = $( columnIndex + 1 ) ; printf "%s", ( columnIndex > 1 ? "," : "" )
		if ( columnKinds[columnIndex] == "number" && cellText ~ /^(0|[1-9][0-9]*)$/ ) { printf "%s", cellText ; } else { printf "\"" ; emitText( cellText ) ; printf "\"" ; }
	}
	printf "]"
}
END { printf "%s", ( rowCount ? "]}" : "{\"kind\":\"message\",\"level\":\"info\",\"text\":\"Nothing is recorded for this.\"}" ) ; }
