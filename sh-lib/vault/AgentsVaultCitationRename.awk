## Takes a file, with the old and the new item name in the environment REN_OLD and REN_NEW; gives the file with every citation of the old name matched whole, not followed or preceded by a character a name goes on with
## (letters, digits, `_`, `-`), replaced by the new name. Exits 0 where it changed a place, 1 where it changed none.
BEGIN { oldText = ENVIRON["REN_OLD"] ; newText = ENVIRON["REN_NEW"] ; changedFlag = 0 ; }
{
	lineText = $0 ; outText = ""
	while ( ( atIndex = index( lineText, oldText ) ) > 0 ) {
		beforeChar = ( atIndex > 1 ) ? substr( lineText, atIndex - 1, 1 ) : ""
		afterChar = substr( lineText, atIndex + length( oldText ), 1 )
		if ( beforeChar !~ /[A-Za-z0-9_-]/ && afterChar !~ /[A-Za-z0-9_-]/ ) { outText = outText substr( lineText, 1, atIndex - 1 ) newText ; changedFlag = 1 ; }
		else { outText = outText substr( lineText, 1, atIndex - 1 + length( oldText ) ) ; }
		lineText = substr( lineText, atIndex + length( oldText ) )
	}
	print outText lineText
}
END { exit changedFlag ? 0 : 1 ; }
