## Takes a request file and -v blockName; gives the text between its marker lines. Exit 1 where the block is not there.
BEGIN { beginMark = "----- update " blockName " begin -----" ; endPlain = "----- update " blockName " end -----" ; endBare = "----- update " blockName " end (no final line break) -----" ; }
blockState == 0 && $0 == beginMark { blockState = 1 ; next ; }
blockState == 1 && ( $0 == endPlain || $0 == endBare ) { blockState = 2 ; isBare = ( $0 == endBare ) ; next ; }
blockState == 1 { blockLines[++lineCount] = $0 ; next ; }
END {
	if ( blockState != 2 ) { exit 1 ; }
	for ( lineAt = 1 ; lineAt <= lineCount ; lineAt++ ) { if ( lineAt < lineCount || ! isBare ) { printf "%s\n", blockLines[lineAt] ; } else { printf "%s", blockLines[lineAt] ; } ; }
}
