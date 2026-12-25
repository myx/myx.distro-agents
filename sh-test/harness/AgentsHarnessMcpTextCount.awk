#!/usr/bin/env awk
## Takes a text and `wantText`.
## Prints how many times `wantText` occurs in the text, the occurrences not overlapping.
{ bodyText = bodyText $0 ; }
END { while ( ( foundAt = index( bodyText, wantText ) ) > 0 ) { seenCount++ ; bodyText = substr( bodyText, foundAt + length( wantText ) ) ; } ; print seenCount + 0 ; }
