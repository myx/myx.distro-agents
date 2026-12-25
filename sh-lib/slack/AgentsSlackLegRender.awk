## Takes the tagged lines of AgentsSlackLegTag.awk, merged and sorted, with a tab as the field separator.
## Gives each head line as `<conversation> | <line>` and each continuation line as it is.
{
	bodyText = $6 ;
	for ( fieldNo = 7 ; fieldNo <= NF ; fieldNo++ ) { bodyText = bodyText "\t" $fieldNo ; }
	if ( $5 == "H" ) { print $4 " | " bodyText ; }
	else { print bodyText ; }
}
