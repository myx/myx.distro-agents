## Takes a board item, with the old and the new name in the environment MDAT_RENAME_OLD and MDAT_RENAME_NEW; gives the item with every place the old name stands, each line, replaced by the new one.
## A literal replace: the names come through ENVIRON, which -v would backslash-decode, and no character of a name is read as a pattern.
BEGIN {
	oldText = ENVIRON["MDAT_RENAME_OLD"] ;
	newText = ENVIRON["MDAT_RENAME_NEW"] ;
	oldLen = length(oldText) ;
}
{
	lineText = $0 ;
	outText = "" ;
	while ( oldLen > 0 && (posAt = index(lineText, oldText)) > 0 ) {
		outText = outText substr(lineText, 1, posAt - 1) newText ;
		lineText = substr(lineText, posAt + oldLen) ;
	}
	print outText lineText ;
}
