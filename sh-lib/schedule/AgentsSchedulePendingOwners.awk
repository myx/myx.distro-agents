#!/usr/bin/env awk

# Takes pending board items, with -v wantMarks. Prints the owner of each item, dispatch-* aside, whose mark is wanted;
# every owner where wantMarks is blank.

FNR == 1 { ownerName = "" ; markName = "" ; if ( $0 != "---" || FILENAME ~ /\/dispatch-[^\/]*$/ ) nextfile ; next ; }
$0 == "---" { if ( ownerName != "" && ( wantMarks == "  " || index( wantMarks, " " markName " " ) ) ) print ownerName ; nextfile ; }
index( $0, "owner: " ) == 1 { ownerName = substr( $0, 8 ) ; }
index( $0, "mark: " ) == 1 { markName = substr( $0, 7 ) ; }
