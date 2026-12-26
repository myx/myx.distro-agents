## Takes -v scopeWord (the scope asked, or `team`) and the rows of AgentsToolsContactsHolders on standard input, `HOLDER: <contact id> <tier> <scope or team>` a line.
## Gives `store holders present <count> <scope>` first, then `holder <contact id> <tier> <scope or team>` for each row, tab separated, in the order given.
BEGIN { OFS = "\t" ; }
NF { sub( /^HOLDER: /, "" ) ; rowList[ ++rowCount ] = $0 ; }
END {
	print "store", "holders", "present", rowCount + 0, scopeWord ;
	for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) { print "holder", rowList[ rowAt ] ; } ;
}
