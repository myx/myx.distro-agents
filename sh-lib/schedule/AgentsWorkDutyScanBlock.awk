## Takes the scan file of a duty, with -v blockBound (the bytes shown at most); gives a blank line, a heading that carries the time of the scan's first line (the words after `, taken `), the lines
## from the first up to the bound cut at a whole line, and the reply layer's KEPT lines: one where all of it is shown, else two that name the line to read on from.
NR == 1 { blockTime = "" ; if ( match( $0, /^.*, taken / ) && RLENGTH < length( $0 ) ) { blockTime = ", taken " substr( $0, RLENGTH + 1 ) ; } ; printf "\n\n## Your scan file%s\n\n", blockTime ; }
{ blockBytes += length( $0 ) + 1 ; if ( ! blockCut && blockBytes <= blockBound ) { print ; blockShown = NR ; } else { blockCut = 1 ; } ; }
END {
	if ( NR == 0 ) { printf "\n\n## Your scan file\n\n" ; }
	if ( blockShown < NR ) {
		printf "... KEPT: the whole scan, %d bytes in %d lines, is in %s -- lines 1 to %d are shown above ...\n", blockBytes, NR, FILENAME, blockShown ;
		printf "... read the rest, lines %d to %d, by line range: Read file_path=%s offset=%d limit=%d ...\n", blockShown + 1, NR, FILENAME, blockShown + 1, NR - blockShown ;
	} else {
		printf "... KEPT: the whole scan, %d bytes in %d lines, is in %s -- all of it is shown above ...\n", blockBytes, NR, FILENAME ;
	}
}
