#!/usr/bin/env awk
## Takes -v dirPath, -v logDir, -v stemText and -v fileCount, and reads no input.
## Writes fileCount notes `note-<stemText>-<n>.md` into dirPath and fileCount logs `session-<stemText>-<n>.log` into logDir, each of one line.
BEGIN {
	for ( fileNo = 1 ; fileNo <= fileCount ; fileNo++ ) {
		itemPath = dirPath "/note-" stemText "-" fileNo ".md" ; printf "old\n" > itemPath ; close( itemPath ) ;
		logPath = logDir "/session-" stemText "-" fileNo ".log" ; printf "line\n" > logPath ; close( logPath ) ;
	}
}
