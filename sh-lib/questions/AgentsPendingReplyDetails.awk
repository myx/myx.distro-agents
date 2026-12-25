#!/usr/bin/env awk
## Takes the record names on the first input, `-`, a name as the first tab-separated field of each line, then the records themselves as files.
## Prints `<name> TAB <addressee> TAB <item> TAB <question>` for each name in the order given: the first 200 bytes of the question, and `-` for an addressee or item the record lacks or for a record that was not given.
function detailClose() {
	if ( detailFile == "" ) { return ; } ;
	gsub( /[ \t\r]+/, " ", detailAsk ) ;
	sub( /^ /, "", detailAsk ) ;
	if ( length( detailAsk ) > 200 ) { detailAsk = substr( detailAsk, 1, 200 ) ; sub( /[\300-\377][\200-\277]*$/, "", detailAsk ) ; } ;
	detailRow[detailFile] = ( detailTo == "" ? "-" : detailTo ) "\t" ( detailItem == "" ? "-" : detailItem ) "\t" detailAsk ;
} ;
FNR == NR { split( $0, detailField, "\t" ) ; if ( detailField[1] != "" ) { detailName[++detailCount] = detailField[1] ; } next ; }
FNR == 1 { detailClose() ; detailFile = FILENAME ; sub( /^.*\//, "", detailFile ) ; detailTo = "" ; detailItem = "" ; detailAsk = "" ; detailFront = 0 ; detailQuestion = 0 ; }
FNR == 1 && $0 == "---" { detailFront = 1 ; next ; }
detailFront && $0 == "---" { detailFront = 0 ; next ; }
detailFront && index( $0, "address-to: " ) == 1 { detailTo = substr( $0, 13 ) ; next ; }
detailFront && index( $0, "item: " ) == 1 { detailItem = substr( $0, 7 ) ; next ; }
detailFront { next ; }
$0 == "# Question asked" { detailQuestion = 1 ; next ; }
detailQuestion && length( detailAsk ) < 300 { detailAsk = detailAsk " " $0 ; }
END {
	detailClose() ;
	for ( detailAt = 1 ; detailAt <= detailCount ; detailAt++ ) { print detailName[detailAt] "\t" ( detailName[detailAt] in detailRow ? detailRow[detailName[detailAt]] : "-\t-\t" ) ; } ;
}
