## For AgentsEventTrackPostCheck: how many lines stand in the boxes dated 1893456123.
/^BOX / { boxOn = ( index( $0, "^1893456123^" ) > 0 ) ; next ; } boxOn { lineCount++ ; } END { print lineCount + 0 ; }
