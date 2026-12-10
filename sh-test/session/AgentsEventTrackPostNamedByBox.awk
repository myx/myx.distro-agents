## For AgentsEventTrackPostCheck: the box header over the line that names `by *tooling*`.
/^BOX / { boxHeader = $0 ; next ; } index( $0, "by *tooling*" ) > 0 { print boxHeader ; }
