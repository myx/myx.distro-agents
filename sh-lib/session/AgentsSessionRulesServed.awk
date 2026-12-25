## Takes the served-rules file of a session (`<cut> <key> <reached line> <total>` rows), with -v cutCount, -v readKey (the rule read), -v readFirst, -v readLast, -v readTotal (the lines this read showed and the file's total)
## and -v alsoText (the keys served with it, spaced); gives the file as it stands after the read: the rows of this cut, the read key's reach moved on where this read joins it, the also-keys marked whole once the key is read whole.
BEGIN { reachLine = 0 ; alsoCount = split( alsoText, alsoKey, " " ) ; for ( alsoAt = 1 ; alsoAt <= alsoCount ; alsoAt++ ) alsoSet[alsoKey[alsoAt]] = 1 ; }
$1 != cutCount { next ; }
$2 == readKey { if ( $4 == readTotal ) reachLine = $3 + 0 ; next ; }
{ rowText[++rowCount] = $0 ; rowName[rowCount] = $2 ; }
END {
	if ( readFirst + 0 <= reachLine + 1 && readLast + 0 > reachLine ) reachLine = readLast + 0 ;
	whole = ( reachLine >= readTotal + 0 ) ;
	for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) if ( ! ( whole && ( rowName[rowAt] in alsoSet ) ) ) print rowText[rowAt] ;
	print cutCount, readKey, reachLine, readTotal ;
	if ( whole ) for ( alsoAt = 1 ; alsoAt <= alsoCount ; alsoAt++ ) print cutCount, alsoKey[alsoAt], 1, 1 ;
}
