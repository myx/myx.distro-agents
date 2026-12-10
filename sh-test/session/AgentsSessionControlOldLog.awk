#!/usr/bin/env awk
## Takes nothing; prints 4000 numbered old log lines, over the 128 KiB bound of a control log.
BEGIN { for ( lineAt = 1 ; lineAt <= 4000 ; lineAt++ ) { printf "2026-10-13T00:00:00Z old line %05d of a log that grew and grew and grew\n", lineAt ; } ; }
