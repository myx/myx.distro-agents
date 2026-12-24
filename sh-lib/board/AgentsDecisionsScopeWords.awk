## The scopes an item names. Takes the item; prints the words of its frontmatter's projects:, products: and item-products: lines.
NR == 1 && $0 == "---" { inFm = 1 ; next ; }
inFm && $0 == "---" { exit ; }
inFm && /^(projects|products|item-products): / { sub( /^[a-z-]+: /, "" ) ; gsub( /,/, " " ) ; print ; }
