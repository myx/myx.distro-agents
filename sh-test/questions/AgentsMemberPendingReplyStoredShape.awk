## The lines of the stored part that are no `<name>: <text>`. Takes a read's output; prints their count.
storedPart && $0 != "" && $0 !~ /^[a-z][a-z0-9_.-]*: / { badLines++ ; }
index( $0, "PENDING-REPLY-STORED: " ) == 1 { storedPart = 1 ; }
END { print badLines + 0 ; }
