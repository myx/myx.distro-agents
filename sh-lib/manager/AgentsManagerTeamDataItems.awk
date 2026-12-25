## Takes the `wc -c` listing of the item files of one folder, with -v OFS TAB, -v storeName, -v folderName and -v rootPrefix (the folder's path with its last `/`); gives a row an item, the stamp first for the sort:
## `<stamp> item <store> <folder> <name> <bytes> <stamp> <type> <status> <owner> <date>`, the four headers read from the frontmatter, the first of each, within its first 200 lines; blanks in a value read `_`, an absent one `-`.
function fieldCell( cellValue ) { gsub( /[ \t]+/, "_", cellValue ) ; return cellValue == "" ? "-" : cellValue ; }
function frontRead( filePath,    lineText, lineCount, frontKey ) {
	split( "", frontMap ) ; lineCount = 0
	while ( ( getline lineText < filePath ) > 0 ) {
		lineCount++
		if ( lineCount == 1 ) { if ( lineText != "---" ) break ; continue ; }
		if ( lineText == "---" || lineCount > 200 ) break
		if ( match( lineText, /^(type|status|owner|date):/ ) ) {
			frontKey = substr( lineText, 1, RLENGTH - 1 ) ; lineText = substr( lineText, RLENGTH + 1 ) ; sub( /^[ \t]+/, "", lineText ) ; sub( /[ \t\r]+$/, "", lineText )
			if ( !( frontKey in frontMap ) ) frontMap[ frontKey ] = lineText
		}
	}
	close( filePath )
}
{
	byteCount = $1 ; itemName = $0 ; sub( /^[ \t]*[0-9]+[ \t]/, "", itemName ) ; if ( index( itemName, rootPrefix ) != 1 ) next ; frontRead( itemName ) ; itemName = substr( itemName, length( rootPrefix ) + 1 )
	gsub( /[ \t]/, "_", itemName ) ; itemStamp = "-" ; if ( match( itemName, /[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T[0-9][0-9][0-9][0-9]/ ) ) itemStamp = substr( itemName, RSTART, RLENGTH )
	print itemStamp, "item", storeName, folderName, itemName, byteCount, itemStamp, fieldCell( frontMap[ "type" ] ), fieldCell( frontMap[ "status" ] ), fieldCell( frontMap[ "owner" ] ), fieldCell( frontMap[ "date" ] ) ;
}
