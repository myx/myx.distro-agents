#!/usr/bin/env awk

# Takes the rendering of the session chat source. Gives it with each `# via <source>` heading turned into an `# arrived on:` block that ends with `# --- end ---`, and a source line that reads as a mark of the wait set one space in.
/^# via / { if ( blockOpen ) { print "# --- end ---" ; } ; print "# arrived on: " substr( $0, 7 ) ; print "# --- what that source holds now follows ---" ; blockOpen = 1 ; next ; }
{ print ( $0 ~ /^(WAIT-|# --- |# arrived on: )/ ? " " $0 : $0 ) ; }
END { if ( blockOpen ) { print "# --- end ---" ; } ; }
