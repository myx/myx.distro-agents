## Takes post bodies, each a file; -v wantedText=<text>. Gives how many of those files hold the text.
index( $0, wantedText ) && ! seenFile[ FILENAME ]++ { fileCount++ ; }
END { print fileCount + 0 ; }
