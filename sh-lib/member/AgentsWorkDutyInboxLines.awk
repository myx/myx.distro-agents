## Takes the inbox scan of the coordinator's work duty (`## inbox/<file>` blocks with from, date and body-lines headers) and -v lockFile; gives one line for each item:
## file name, sender, date and the first body line cut at 300 bytes. The standing state-and-lock notes are written whole to the lock file, which opens the scan.
BEGIN { printf "" > lockFile ; }
pendingBlank { pendingBlank = 0 ; if ( $0 !~ /^## inbox\// ) { print "" ; } ; }
inBlock == 3 {
	if ( blockLock ) { print > lockFile ; }
	else {
		if ( length( blockFirst ) > 300 ) { blockFirst = substr( blockFirst, 1, 300 ) ; sub( /[\300-\377][\200-\277]*$/, "", blockFirst ) ; }
		printf "- %s | from %s | %s | %s\n", blockName, blockFrom, blockDate, blockFirst ; pendingBlank = 1 ;
	}
	inBlock = 0 ; next ;
}
inBlock == 2 {
	if ( blockLock ) { print > lockFile ; }
	if ( blockFirst == "-" && $0 ~ /[^ \t]/ ) { blockFirst = $0 ; }
	bodyLeft-- ; if ( bodyLeft == 0 ) { inBlock = 3 ; }
	next ;
}
inBlock == 1 {
	if ( blockLock ) { print > lockFile ; }
	if ( $0 ~ /^body-lines: / ) { bodyLeft = substr( $0, 13 ) + 0 ; inBlock = ( bodyLeft > 0 ) ? 2 : 3 ; }
	else if ( $0 ~ /^from: / ) { blockFrom = substr( $0, 7 ) ; }
	else if ( $0 ~ /^date: / ) { blockDate = substr( $0, 7 ) ; }
	next ;
}
/^## inbox\// {
	blockName = substr( $0, 4 ) ; blockFrom = "-" ; blockDate = "-" ; blockFirst = "-" ; inBlock = 1 ;
	blockLock = ( blockName ~ /^inbox\/note-.*-state-and-lock\.md$/ ) ;
	if ( blockLock ) { print > lockFile ; }
	next ;
}
{ print ; }
