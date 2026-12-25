#!/usr/bin/env awk

# Takes -v wantLines and the thread rendering of AgentsSessionThreadRead.awk. Gives `<speaker><TAB><text>` for the last wantLines messages,
# each message's lines joined with one space.
/^20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9:]+Z [^ ]+ -> / {
	heldNo++ ; heldSpeaker[heldNo] = $2 ; heldText[heldNo] = "" ; next ;
}
NF && heldNo > 0 { heldText[heldNo] = ( heldText[heldNo] == "" ? $0 : heldText[heldNo] " " $0 ) ; }
END {
	firstNo = heldNo - wantLines + 1 ; if ( firstNo < 1 ) { firstNo = 1 ; }
	for ( heldAt = firstNo ; heldAt <= heldNo ; heldAt++ ) { print heldSpeaker[heldAt] "\t" heldText[heldAt] ; }
}
