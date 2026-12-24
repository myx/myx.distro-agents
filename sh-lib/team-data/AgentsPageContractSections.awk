## The sections table of a page contract. Takes the contract file. Reads the table under its `## Sections` heading, a row `| heading | presence | shape | columns | field |`, the header row and the rule row left out.
## Prints the rows as one line, `<heading>|<presence>|<shape>|<columns>|<field>`, a semicolon between rows, which is the `sectionSpec` of AgentsPageContractCheck.awk. With `-v listMode=fields` it prints instead the
## `fieldMap` of AgentsContactsProductCardRead.awk: `<heading>=<field>`, a semicolon between, for each row whose field is not `-`. Prints nothing where the contract has no such table.
BEGIN { FS = "|" ; }
$0 ~ /^## / { inSections = ( $0 == "## Sections" ) ; next ; }
inSections && $0 ~ /^\|/ && $0 !~ /^\|[-| ]+\|$/ && $2 !~ /^ *heading *$/ {
	for ( cellAt = 2 ; cellAt <= 6 ; cellAt++ ) {
		cellText = $cellAt ;
		gsub( /^ +| +$/, "", cellText ) ;
		rowCells[ cellAt ] = cellText ;
	}
	specText = specText ( specText == "" ? "" : ";" ) rowCells[ 2 ] "|" rowCells[ 3 ] "|" rowCells[ 4 ] "|" rowCells[ 5 ] "|" rowCells[ 6 ] ;
	if ( rowCells[ 6 ] != "-" ) fieldText = fieldText ( fieldText == "" ? "" : ";" ) rowCells[ 2 ] "=" rowCells[ 6 ] ;
}
END { if ( listMode == "fields" ) { if ( fieldText != "" ) print fieldText ; } else if ( specText != "" ) print specText ; }
