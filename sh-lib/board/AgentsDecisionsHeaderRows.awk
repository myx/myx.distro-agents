## A record's frontmatter as rows. Takes the record; prints `<name><TAB><value>` for each `name: value` line.
$0 == "---" { if ( ++dashCount == 2 ) { exit ; } next ; }
dashCount == 1 { colonAt = index( $0, ": " ) ; if ( colonAt > 1 ) { printf "%s\t%s\n", substr( $0, 1, colonAt - 1 ), substr( $0, colonAt + 2 ) ; } ; }
