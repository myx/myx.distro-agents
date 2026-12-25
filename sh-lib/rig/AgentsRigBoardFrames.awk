## AgentsRigBoardFrames.awk -- the rig side of a board sync: what the client does not hold, as JSON frames. Needs LC_ALL=C, -f AgentsRigJsonEmit.awk first, and -v boardRoot=<the board folder, with its closing slash>.
## Standard input: `M <TAB> key <TAB> stamp` for each item the client holds, then the `cksum` lines `crc size path` of each item the board has.
## It gives an `item` frame (key, stamp `crc-size`, content) for each item the client does not hold, then a `gone` frame for each held key the board lost. The lines of a content are joined with \n.
BEGIN { FS = "\t" ; }
$1 == "M" && NF == 3 { heldStamp[$2] = $3 ; next ; }
$1 == "M" { next ; }
{
	fieldCount = split( $0, fieldParts, " " )
	if ( fieldCount < 3 ) { next ; }
	itemPath = substr( $0, length( fieldParts[1] ) + length( fieldParts[2] ) + 3 )
	if ( index( itemPath, boardRoot ) != 1 ) { next ; }
	itemKey = substr( itemPath, length( boardRoot ) + 1 ) ; itemStamp = fieldParts[1] "-" fieldParts[2]
	seenKey[itemKey] = 1
	if ( heldStamp[itemKey] == itemStamp ) { next ; }
	printf "{\"frameOp\":\"item\",\"itemKey\":\"%s\",\"itemStamp\":\"%s\",\"itemContent\":\"", itemKey, itemStamp
	while ( ( getline itemLine < itemPath ) > 0 ) { emitText( itemLine ) ; printf "%s", "\\n" ; }
	close( itemPath )
	printf "\"}\n"
}
END {
	for ( heldKey in heldStamp ) { if ( !( heldKey in seenKey ) ) { printf "{\"frameOp\":\"gone\",\"itemKey\":\"%s\"}\n", heldKey ; } ; }
}
