#!/usr/bin/env awk
## Takes text on standard input or in files.
## Prints it without its leading and trailing blank lines.
NF || seenFlag { seenFlag = 1 ; lineList[++lineCount] = $0 ; }
END { while ( lineCount > 0 && lineList[lineCount] == "" ) { lineCount-- ; } for ( lineAt = 1 ; lineAt <= lineCount ; lineAt++ ) { print lineList[lineAt] ; } ; }
