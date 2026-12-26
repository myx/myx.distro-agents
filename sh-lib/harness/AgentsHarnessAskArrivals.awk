#!/usr/bin/env awk

# Takes the output of a wait, with -v ownHead (the `# arrived on:` line of the asking call's own ask), -v ownFile and -v otherFile (the two files it writes).
# Writes the block of the own ask, `WAIT-RESULT: RECEIVED` ahead of it, to ownFile, and every other line to otherFile. Prints nothing.
BEGIN { printf "" > ownFile ; printf "" > otherFile ; }
$0 == ownHead { inOwn = 1 ; print "WAIT-RESULT: RECEIVED" > ownFile ; }
inOwn { print > ownFile ; if ( $0 == "# --- end ---" ) { inOwn = 0 ; } next ; }
{ print > otherFile ; }
