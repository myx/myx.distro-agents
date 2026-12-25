#!/usr/bin/env awk

# Takes -v skipFile (a file whose lines start with the names to skip) and names on stdin, a line each. Gives the names that none of those lines starts with.
BEGIN { while ( ( getline oneLine < skipFile ) > 0 ) { split( oneLine, oneWord, " " ) ; isSkipped[oneWord[1]] = 1 ; } ; close( skipFile ) ; }
! ( $0 in isSkipped )
