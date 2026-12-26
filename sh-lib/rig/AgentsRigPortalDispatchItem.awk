## AgentsRigPortalDispatchItem.awk -- the text of one board item, its front matter left out, as the frame `dispatch-item` of the rig portal: {id, state, text, more}. Takes the item file.
## Text past `textLimit` bytes is cut at a line, and `more` says so.
## Use as `LC_ALL=C awk -v itemId=<id> -v itemState=<state> -v textLimit=<bytes> -f AgentsRigJsonEmit.awk -f AgentsRigPortalDispatchItem.awk <item file>`.
BEGIN { printf "{\"command\":\"dispatch-item\",\"arguments\":{\"id\":\"%s\",\"state\":\"%s\",\"text\":\"", itemId, itemState ; }
NR == 1 && $0 == "---" { inFront = 1 ; next ; }
inFront { if ( $0 == "---" ) { inFront = 0 ; } next ; }
! textBegun && $0 == "" { next ; }
{
	textBegun = 1 ; textBytes += length( $0 ) + 1
	if ( textCut || textBytes > textLimit ) { textCut = 1 ; next ; }
	emitText( $0 ) ; printf "\\n"
}
END { printf "\",\"more\":%s}}\n", ( textCut ? "true" : "false" ) ; }
