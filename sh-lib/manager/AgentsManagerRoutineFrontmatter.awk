#!/usr/bin/env awk

# Takes a routine file. Gives each `key: value` line of its front matter as `fm<TAB>key<TAB>value`, the trailing blanks of the value cut, in the order of the file.
NR == 1 && $0 == "---" { frontFlag = 1 ; next ; }
frontFlag && $0 == "---" { exit ; }
frontFlag {
	colonAt = index( $0, ": " ) ;
	if ( colonAt == 0 ) { next ; }
	keyName = substr( $0, 1, colonAt - 1 ) ;
	valueText = substr( $0, colonAt + 2 ) ;
	sub( /[ \t]+$/, "", valueText ) ;
	print "fm\t" keyName "\t" valueText ;
}
