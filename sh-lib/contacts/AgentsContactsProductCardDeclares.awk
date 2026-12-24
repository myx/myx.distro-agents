## The `Declares:` lines that the product cards propose. Takes on standard input the `projprod` rows of the product map (TAB: projprod, project, product), a line `#--`, then for each card the output of
## `--product-card-read <id> --projects` (the row `CARD: <id> <page id> <title>`, then its `CARD-PROJECT: <repository> <project>` rows). For each `CARD-PROJECT` row whose project does not declare the product of the
## card it prints `PROPOSAL-DECLARE: <project> <product id> <repository>`, once for each such triple, in the order read.
BEGIN { FS = "\t" ; }
$0 == "#--" { cardsStarted = 1 ; next ; }
! cardsStarted { if ( $1 == "projprod" ) declaredPair[ $2, $3 ] = 1 ; next ; }
/^CARD: / { split( $0, cardWord, " " ) ; cardProduct = cardWord[ 2 ] ; next ; }
/^CARD-PROJECT: / {
	split( $0, linkWord, " " ) ;
	projectName = linkWord[ 3 ] ;
	if ( projectName == "-" || ( projectName, cardProduct ) in declaredPair || ( projectName SUBSEP cardProduct SUBSEP linkWord[ 2 ] ) in proposedTriple ) next ;
	proposedTriple[ projectName SUBSEP cardProduct SUBSEP linkWord[ 2 ] ] = 1 ;
	print "PROPOSAL-DECLARE: " projectName " " cardProduct " " linkWord[ 2 ] ;
}
