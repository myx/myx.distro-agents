#!/usr/bin/env awk

# Takes the lines of an IMAP session. Gives the message numbers of its `* SEARCH` line, one a line, and exit 1 where it has none.
{ sub( /\r$/, "" ) ; }
/^\* SEARCH/ { searchSeen = 1 ; for ( fieldAt = 3 ; fieldAt <= NF ; fieldAt++ ) { print $fieldAt ; } ; }
END { if ( ! searchSeen ) { exit 1 ; } ; }
