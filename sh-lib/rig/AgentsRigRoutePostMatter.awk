## Takes an item file (a frontmatter between `---` lines first, or none), with -v kindName (`Inquiry` or `Task`); gives the title of the item: the text after the first body line that starts `# <kind>: `.
BEGIN { prefixText = "# " kindName ": " ; }
NR == 1 && $0 == "---" { frontFlag = 1 ; next ; }
frontFlag && $0 == "---" { frontFlag = 0 ; next ; }
frontFlag { next ; }
index( $0, prefixText ) == 1 { print substr( $0, length( prefixText ) + 1 ) ; exit ; }
