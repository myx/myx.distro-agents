## The scope lines of a board item. Takes the item. Prints the first line of each of the keys `mdsc-select-projects`, `mdsc-project-selector`, `item-products`, `projects` and `products` in its front matter, as the
## item has it, in the item’s order. Prints nothing for a file with no front matter or none of these keys.
NR == 1 { if ( $0 != "---" ) exit ; inFront = 1 ; next ; }
inFront && $0 == "---" { exit ; }
inFront && /^(mdsc-select-projects|mdsc-project-selector|item-products|projects|products): / {
	keyName = $0 ;
	sub( /:.*$/, "", keyName ) ;
	if ( ! ( keyName in keySeen ) ) { keySeen[ keyName ] = 1 ; print ; }
}
