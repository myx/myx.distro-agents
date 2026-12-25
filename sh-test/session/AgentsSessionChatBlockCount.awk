#!/usr/bin/env awk

# Takes a session chat file, with wantText set by -v to the tail of a block head after its stamp (` <from> -> <to>:`) and bodyText to a body line. Prints how many blocks with that head hold that line as the first line under it.

/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9:]*Z .* -> .*:$/ { headFlag = ( substr( $0, 21 ) == wantText ) ; next ; }

headFlag && $0 == bodyText { blockCount++ ; }

{ headFlag = 0 ; }

END { print blockCount + 0 ; }
