#!/usr/bin/env awk
## Takes the rows of a session read (-F TAB); gives the four token figures of every store row, then their sums
## over the rows whose four are all numbers: `<run>=in,read,write,out ... / in read write out`.
$1 == "store" {
	printf "%s=%s,%s,%s,%s ", $2, $5, $6, $7, $8 ;
	if ( $5 $6 $7 $8 ~ /^[0-9]+$/ ) { sumIn += $5 ; sumRead += $6 ; sumWrite += $7 ; sumOut += $8 ; }
}
END { print "/ " sumIn + 0, sumRead + 0, sumWrite + 0, sumOut + 0 ; }
