#!/usr/bin/env awk

# Takes a text file. Gives its last non-empty line cut to 200 characters, or nothing where it has none.
length( $0 ) > 0 { lastLine = $0 ; }
END { if ( lastLine != "" ) { print substr( lastLine, 1, 200 ) ; } ; }
