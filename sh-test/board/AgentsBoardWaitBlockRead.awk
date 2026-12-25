#!/usr/bin/env awk

# Takes a session chat file. Prints it as a Wait reads a block: each `# via` line opens a block with its arrival line, and a block is closed before the next one opens and at the end.

{
	if ( $0 ~ /^# via / ) {
		if ( openFlag ) { print "# --- end ---" ; } ;
		print "# arrived on: " substr( $0, 7 ) ;
		print "# --- what that source holds now follows ---" ;
		openFlag = 1 ;
		next ;
	} ;
	print ;
}

END { if ( openFlag ) { print "# --- end ---" ; } ; }
