## Takes (-F '|') the list `file|lines|text|reason`, then `file:line:text` sites. Gives `SITE:` for every site the list
## does not take, and `LIST:` for every line of the list that takes another number than it says.
FILENAME == ARGV[1] {
	if ( NF != 4 || $2 !~ /^[0-9]+$/ || $3 == "" || length( $4 ) < 20 ) { print "LIST: not `file|lines|text|reason`: " $0 ; next ; }
	listTotal++ ; listFile[listTotal] = $1 ; listWant[listTotal] = $2 + 0 ; listText[listTotal] = $3 ; listGot[listTotal] = 0 ; next ;
}
{
	siteFile = substr( $0, 1, index( $0, ":" ) - 1 ) ; siteTaken = 0 ;
	for ( listAt = 1 ; listAt <= listTotal && ! siteTaken ; listAt++ ) { if ( listFile[listAt] == siteFile && index( $0, listText[listAt] ) ) { listGot[listAt]++ ; siteTaken = 1 ; } ; }
	if ( ! siteTaken ) { print "SITE: " $0 ; }
}
END { for ( listAt = 1 ; listAt <= listTotal ; listAt++ ) { if ( listGot[listAt] != listWant[listAt] ) { print "LIST: " listFile[listAt] " holds `" listText[listAt] "` on " listGot[listAt] " line(s), the list says " listWant[listAt] ; } ; } ; }
