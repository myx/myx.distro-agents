## Takes rendered notebook lines and -v byteCap; gives them up to that many bytes, then one TRUNCATED line.
cutSaid { next ; }
{
	shownBytes = shownBytes + length( $0 ) + 1 ;
	if ( shownBytes > byteCap ) { print "... TRUNCATED: the rest of this notebook is over the " byteCap "-byte cap of this reader ..." ; cutSaid = 1 ; next ; }
	print ;
}
