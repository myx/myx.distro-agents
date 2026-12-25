#!/usr/bin/env awk

# Takes text. Gives it with each run of blank lines kept in front of the next line that holds text, and the blank lines at its end left out.
$0 == "" { blankCount++ ; next ; }
{ while ( blankCount > 0 ) { print "" ; blankCount-- ; } ; blankCount = 0 ; print ; }
