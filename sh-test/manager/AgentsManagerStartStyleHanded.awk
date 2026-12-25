#!/usr/bin/env awk
## Takes the TAB rows the rig's python3 wrote down, with wantScreen, wantWs and wantTool set. Prints what the one start handed the screen after its workspace and its tools: `nothing`, or the words with a space between them, `other-start` where the screen was not started as the start starts it, `starts:<n>` where it was not started once.
$1 == "start" {
	startCount++
	if ( $2 != "-I" || $3 != "-B" || $4 != wantScreen || $5 != "--workspace" || $6 != wantWs || $7 != "--tools" || $8 != wantTool ) { saidText = "other-start" ; next ; }
	saidText = ""
	for ( fieldIndex = 9 ; fieldIndex <= NF ; fieldIndex++ ) saidText = saidText ( saidText == "" ? "" : " " ) $fieldIndex
	if ( saidText == "" ) saidText = "nothing"
}
END { print ( startCount == 1 ) ? saidText : "starts:" startCount + 0 ; }
