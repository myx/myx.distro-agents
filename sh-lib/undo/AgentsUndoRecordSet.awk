#!/usr/bin/env awk

# Takes the environment UNDO_SET_KEY and UNDO_SET_VALUE and a record file of `<key>: <value>` lines. Gives the file with the line of that key set, the first one kept and any other dropped, or the line added at the end.
BEGIN { setKey = ENVIRON["UNDO_SET_KEY"] ; setLine = setKey ": " ENVIRON["UNDO_SET_VALUE"] ; }
{ if ( index( $0, setKey ": " ) == 1 ) { if ( ! lineWritten ) { print setLine ; lineWritten = 1 ; } ; next ; } ; print ; }
END { if ( ! lineWritten ) { print setLine ; } ; }
