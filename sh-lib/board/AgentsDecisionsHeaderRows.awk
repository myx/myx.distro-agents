## A record's frontmatter as rows. Takes the record; prints `<name><TAB><value>` for each `name: value` line.
$0 == "---" { if ( ++dashes == 2 ) { exit ; } next ; }
dashes == 1 { colon = index( $0, ": " ) ; if ( colon > 1 ) { printf "%s\t%s\n", substr( $0, 1, colon - 1 ), substr( $0, colon + 2 ) ; } ; }
