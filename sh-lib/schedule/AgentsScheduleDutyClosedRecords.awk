#!/usr/bin/env awk

# Takes spawn records, with -v memberName. Prints the path of each record that member owns and that is closed.

function closedSay() { if ( recordOwner == memberName && recordStatus != "" && recordStatus != "spawn-started" ) print recordPath ; }
FNR == 1 { if ( NR > 1 ) closedSay() ; recordPath = FILENAME ; recordOwner = "" ; recordStatus = "" ; fenceCount = 0 ; }
$0 == "---" { fenceCount++ ; next ; }
fenceCount == 1 && index( $0, "owner: " ) == 1 && recordOwner == "" { recordOwner = substr( $0, 8 ) ; }
fenceCount == 1 && index( $0, "status: " ) == 1 && recordStatus == "" { recordStatus = substr( $0, 9 ) ; }
END { if ( NR > 0 ) closedSay() ; }
