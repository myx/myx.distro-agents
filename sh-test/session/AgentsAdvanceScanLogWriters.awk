## Takes the spawn proxy includes; gives `<appending> <truncating>`: the writers of the session log.
index( $0, ">> \"$outputFile\"" ) > 0 { appendCount++ ; }
index( $0, "> \"$outputFile\"" ) > 0 && index( $0, ">> \"$outputFile\"" ) == 0 { truncateCount++ ; }
END { printf "%d %d", appendCount, truncateCount ; }
