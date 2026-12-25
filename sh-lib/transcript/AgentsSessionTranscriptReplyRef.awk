## Takes a kept result, with -v refBytes (its size), -v refMore (the closing hint) and in the environment refPath (where it is kept) and refOrigin (the file a Read read, may be empty);
## gives its preview, at least ten lines and at most about 1 KiB over that, never over 3.5 KiB, then the lines that say where the whole is kept and how to read the rest.
{ byteTotal += length( $0 ) + 1 ; if ( NR > 10 && byteTotal > 3584 ) { next ; } ; if ( byteTotal <= 1024 ) { fitLines = NR ; } ; if ( byteTotal <= 3584 ) { capLines = NR ; } ; keptLine[ NR ] = $0 ; seenLines = NR ; }
END {
	refPath = ENVIRON["refPath"] ; refOrigin = ENVIRON["refOrigin"] ; refLines = NR ;
	shownLines = ( fitLines > 10 ) ? fitLines : 10 ; if ( shownLines > seenLines ) { shownLines = seenLines ; } ; if ( shownLines > capLines ) { shownLines = capLines ; } ;
	for ( lineNo = 1 ; lineNo <= shownLines ; lineNo++ ) { print keptLine[ lineNo ] ; }
	if ( shownLines == 0 && seenLines > 0 ) {
		print substr( keptLine[ 1 ], 1, 1024 )
		printf "... KEPT: the whole result, %d bytes in %d lines, is in %s -- its line 1 is too long to show, and its first 1024 bytes are shown above ...\n", refBytes, refLines, refPath
		if ( refOrigin != "" ) { printf "... read it by line range: Read file_path=%s offset=1 limit=1 ...\n", refOrigin ; }
		else { printf "... read it by line range: Read file_path=%s offset=1 limit=%d ...\n", refPath, refLines ; }
		print refMore ;
	} else if ( shownLines >= refLines ) {
		printf "... KEPT: the whole result, %d bytes in %d lines, is in %s -- all of it is shown above ...\n", refBytes, refLines, refPath
	} else {
		printf "... KEPT: the whole result, %d bytes in %d lines, is in %s -- lines 1 to %d are shown above ...\n", refBytes, refLines, refPath, shownLines
		nextLine = shownLines + 1 ; if ( match( keptLine[ shownLines ], /^ *[0-9]+\t/ ) ) { nextLine = substr( keptLine[ shownLines ], 1, RLENGTH - 1 ) + 1 ; }
		if ( refOrigin != "" ) { printf "... read the rest from the file itself, by line range: Read file_path=%s offset=%d ...\n", refOrigin, nextLine ; }
		else { printf "... read the rest, lines %d to %d, by line range: Read file_path=%s offset=%d limit=%d ...\n", shownLines + 1, refLines, refPath, shownLines + 1, refLines - shownLines ; }
		print refMore ;
	}
}
