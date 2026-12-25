## Takes board items; -F, and -v wantText=<text>. Gives how many fields of their `access-control:` lines hold the text.
/^access-control: / { for ( fieldAt = 1 ; fieldAt <= NF ; fieldAt++ ) { if ( index( $fieldAt, wantText ) ) { hitCount++ ; } ; } ; }
END { printf "%d", hitCount ; }
