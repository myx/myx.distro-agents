#!/usr/bin/env awk
## Takes -v armName and a shell file with `case` arms.
## Prints how many lines of the arm `--<armName>)` hold a `shift || {` guard, comment lines left out.
{
	lineText = $0 ;
	sub( /^[ \t]+/, "", lineText ) ;
}
index( lineText, "--" armName ")" ) == 1 { insideFlag = 1 ; next ; }
insideFlag && lineText ~ /^;;/ { exit ; }
insideFlag && lineText !~ /^##/ && lineText ~ /shift \|\| \{/ { guardCount++ ; }
END { print guardCount + 0 ; }
