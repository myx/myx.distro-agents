## Takes a text (-v RS=\001) and, in EDIT_OLD, a string; gives how often the string is in the text, counted as the
## replace of AgentsHarnessEditReplace.awk takes it.
BEGIN { editOld = ENVIRON["EDIT_OLD"] ; matchCount = 0 ; }
{
	scanRest = $0 ;
	while ( ( matchPos = index( scanRest, editOld ) ) > 0 ) {
		matchCount = matchCount + 1 ;
		scanRest = substr( scanRest, matchPos + length( editOld ) ) ;
	}
}
END { print matchCount + 0 ; }
