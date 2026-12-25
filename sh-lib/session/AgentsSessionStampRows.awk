#!/usr/bin/env awk

# Takes the environment MDAT_STAMP_KEYS (`<id><TAB><fact>` a line) and the modification seconds that stat printed for those files, a line each in the same order.
# Gives `<id><TAB><fact><TAB><seconds>` for each key whose seconds is a number, and nothing where the two lists differ in length.
BEGIN { OFS = "\t" ; keyTotal = split( ENVIRON["MDAT_STAMP_KEYS"], keyLines, "\n" ) ; gotTotal = 0 ; }
NF { gotTotal++ ; if ( $1 ~ /^[0-9]+$/ ) { secondAt[gotTotal] = $1 ; } ; }
END {
	if ( gotTotal != keyTotal ) { exit ; }
	for ( gotAt = 1 ; gotAt <= keyTotal ; gotAt++ ) {
		if ( ! ( gotAt in secondAt ) ) { continue ; }
		split( keyLines[gotAt], keyParts, "\t" ) ;
		print keyParts[1], keyParts[2], secondAt[gotAt] ;
	}
}
