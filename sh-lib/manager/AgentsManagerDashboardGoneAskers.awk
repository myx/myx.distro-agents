#!/usr/bin/env awk
## Takes the `<asker> <live>` lines, a line `=`, then an asker a line; prints how many of those askers are gone.
$0 == "=" { goneRead = 1 ; next ; }
! goneRead { if ($2 == "no-process" || $2 == "session-ended") goneOf[$1] = 1 ; next ; }
( $1 in goneOf ) { goneCount++ ; }
END { print goneCount + 0 ; }
