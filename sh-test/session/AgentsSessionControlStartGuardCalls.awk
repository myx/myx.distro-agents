## Takes lines of a check and, in -v guardWords, the operations that start threads; gives each line with no `grep`, or
## with an operation named before its `grep`: the lines that call, not those that search.
BEGIN { wordCount = split( guardWords, guardWord, " " ) ; }
{
	grepAt = index( $0, "grep" ) ;
	if ( grepAt == 0 ) { print ; next ; }
	for ( wordNo = 1 ; wordNo <= wordCount ; wordNo++ ) { wordAt = index( $0, guardWord[wordNo] ) ; if ( wordAt > 0 && wordAt < grepAt ) { print ; next ; } ; }
}
