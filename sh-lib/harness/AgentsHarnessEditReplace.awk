## Takes a text (-v RS=\001) and, in EDIT_OLD, EDIT_NEW and EDIT_ALL; gives the text with the first match replaced,
## or every match where EDIT_ALL is not empty. Never `print`: it would end a text that had no last newline with one.
BEGIN { editOld = ENVIRON["EDIT_OLD"] ; editNew = ENVIRON["EDIT_NEW"] ; editAll = ENVIRON["EDIT_ALL"] ; editDone = 0 ; }
{
	outText = "" ;
	scanRest = $0 ;
	while ( ( editAll != "" || ! editDone ) && ( matchPos = index( scanRest, editOld ) ) > 0 ) {
		outText = outText substr( scanRest, 1, matchPos - 1 ) editNew ;
		scanRest = substr( scanRest, matchPos + length( editOld ) ) ;
		editDone = 1 ;
	}
	if ( NR > 1 ) { printf "%s", RS ; }
	printf "%s%s", outText, scanRest ;
}
