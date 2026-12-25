## Takes spawn records as files and -v wantedMembers, member names with a blank at each end.
## Gives one row `<owner> TAB <record path>` for each record of a wanted owner whose status is `spawn-started`, read from its front matter.
function flushRecord() {
	if ( ownerName != "" && statusText == "spawn-started" && index( wantedMembers, " " ownerName " " ) ) { print ownerName "\t" recordPath ; }
	ownerName = "" ; statusText = "" ; fenceCount = 0 ;
}
FNR == 1 { flushRecord() ; recordPath = FILENAME ; }
$0 == "---" { fenceCount++ ; next ; }
fenceCount != 1 { next ; }
index( $0, "owner: " ) == 1 && ownerName == "" { ownerName = substr( $0, 8 ) ; next ; }
index( $0, "status: " ) == 1 && statusText == "" { statusText = substr( $0, 9 ) ; next ; }
END { flushRecord() ; }
