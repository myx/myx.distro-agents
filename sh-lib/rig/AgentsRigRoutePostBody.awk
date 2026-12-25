## Takes an item file (a frontmatter between `---` lines first, or none), with -v kindName (`Inquiry` or `Task`); gives its body: every line after the title line `# <kind>: <title>`, the blank lines straight after the title left out.
BEGIN { prefixText = "# " kindName ": " ; }
NR == 1 && $0 == "---" { frontFlag = 1 ; next ; }
frontFlag && $0 == "---" { frontFlag = 0 ; next ; }
frontFlag { next ; }
!titledFlag && index( $0, prefixText ) == 1 { titledFlag = 1 ; next ; }
titledFlag { if ( !begunFlag && $0 == "" ) { next ; } begunFlag = 1 ; print ; }
