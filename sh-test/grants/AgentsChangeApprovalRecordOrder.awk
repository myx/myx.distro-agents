#!/usr/bin/env awk

# Takes pending records. Prints `<question-ts> TAB <file>` for each, in the order given.

FNR == 1 { fileList[++fileCount] = FILENAME ; }
index( $0, "question-ts: " ) == 1 && ! ( FILENAME in questionTs ) { questionTs[FILENAME] = substr( $0, 14 ) ; }

END { for ( fileNo = 1 ; fileNo <= fileCount ; fileNo++ ) { print questionTs[fileList[fileNo]] "\t" fileList[fileNo] ; } ; }
