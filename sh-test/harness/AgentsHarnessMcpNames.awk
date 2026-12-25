#!/usr/bin/env awk
## Takes the catalogue the MCP mirror renders.
## Prints each tool name it holds, one a line, in the order they stand.
{ lineText = $0 ; while (match(lineText, /\{"name":"[A-Za-z]+"/)) { partText = substr(lineText, RSTART, RLENGTH) ; sub(/.*"name":"/, "", partText) ; sub(/"$/, "", partText) ; print partText ; lineText = substr(lineText, RSTART + RLENGTH) ; } ; }
