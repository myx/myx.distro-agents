#!/usr/bin/env awk
## Takes the output of the include-guard scan, tab separated, and `rowKind`, the first word of the rows wanted.
## Prints each such row as `<file name> <scope> <called>`, the file by its own name without its path and line.
$1 == rowKind { partCount = split( $2, pathPart, "/" ) ; sub( /:[0-9]+$/, "", pathPart[partCount] ) ; print pathPart[partCount] " " $3 " " $4 ; }
