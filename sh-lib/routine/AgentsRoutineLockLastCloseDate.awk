## Takes a standing lock note; gives the value of its frontmatter last-close-date, or nothing.
{ sub( /\r$/, "" ) ; }
$0 == "---" { fenceDepth++ ; if ( fenceDepth >= 2 ) { exit ; } ; next ; }
fenceDepth == 1 && /^last-close-date: / { print substr( $0, 18 ) ; exit ; }
