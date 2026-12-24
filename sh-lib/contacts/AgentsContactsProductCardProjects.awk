## The source projects of the repositories of a product card. Takes on standard input the project ids of the workspace, a line each, a line `#--`, then the rows of the card from AgentsContactsProductCardRead.awk.
## For each row of the Repositories table (`CARD-REPOSITORY: <repository>` TAB `<what it holds>`) it prints `CARD-PROJECT: <repository> <project id>` for each project whose last name segment is the repository, in the order
## the projects came, or `CARD-PROJECT: <repository> -` where there is none. Other rows give none.
BEGIN { FS = "\t" ; }
$0 == "#--" { rowsStarted = 1 ; next ; }
! rowsStarted {
	lastSegment = $0 ;
	sub( /^.*\//, "", lastSegment ) ;
	if ( lastSegment != "" ) { projectCount[ lastSegment ]++ ; projectId[ lastSegment, projectCount[ lastSegment ] ] = $0 ; }
	next ;
}
/^CARD-REPOSITORY: / {
	repoName = $1 ;
	sub( /^CARD-REPOSITORY: /, "", repoName ) ;
	if ( ! ( repoName in projectCount ) ) print "CARD-PROJECT: " repoName " -" ;
	else for ( projectAt = 1 ; projectAt <= projectCount[ repoName ] ; projectAt++ ) print "CARD-PROJECT: " repoName " " projectId[ repoName, projectAt ] ;
}
