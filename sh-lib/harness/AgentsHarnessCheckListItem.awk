## Takes one checklist file and ENVIRON[ "CHECKLIST_WANT" ] (an item's number, its whole text, or the start of its text), [ "CHECKLIST_STATUS" ] (pending, in_progress, completed
## or skipped), [ "CHECKLIST_FORM" ] (the present-continuous form of an item in progress), [ "CHECKLIST_REASON" ] (why a step was skipped), [ "CHECKLIST_OUT" ] (the file the
## changed list is written to) and [ "CHECKLIST_WHOSE" ] (whose list it is, for the sentence). Finds the item, writes the list with that one line changed, and says the outcome
## as one line: `OK: ...` or `ERROR: ... Nothing was written.`
function itemText( lineText ) { sub( /^- \[[ x~-]\] /, "", lineText ) ; sub( / \(in progress: .*$/, "", lineText ) ; sub( / \(skipped: .*$/, "", lineText ) ; sub( / \(due: [^)]*\)$/, "", lineText ) ; sub( / \[step\]$/, "", lineText ) ; sub( / \[parent\]$/, "", lineText ) ; return lineText ; }
{ lineList[++lineNo] = $0 ; if ( $0 ~ /^- \[[ x~-]\] / ) { itemAt[++itemNo] = lineNo ; itemSay[itemNo] = itemText( $0 ) ; } ; }
END {
	wantText = ENVIRON["CHECKLIST_WANT"] ; whoseText = ENVIRON["CHECKLIST_WHOSE"] ; pickNo = 0
	if ( wantText ~ /^[0-9]+$/ ) {
		pickNo = wantText + 0
		if ( pickNo < 1 || pickNo > itemNo ) { printf "ERROR: item %s names no item: the checklist of %s holds %d item(s), numbered from 1. Nothing was written.\n", wantText, whoseText, itemNo ; exit ; }
	} else {
		for ( atIndex = 1 ; atIndex <= itemNo && ! pickNo ; atIndex++ ) { if ( itemSay[atIndex] == wantText ) { pickNo = atIndex ; } ; }
		if ( ! pickNo ) {
			for ( atIndex = 1 ; atIndex <= itemNo ; atIndex++ ) { if ( index( itemSay[atIndex], wantText ) == 1 ) { startsText = startsText ( startCount++ ? ", " : "" ) atIndex ; pickNo = atIndex ; } ; }
			if ( startCount > 1 ) { printf "ERROR: item \"%s\" begins the text of items %s: give its number, or more of its text. Nothing was written.\n", wantText, startsText ; exit ; }
			if ( ! startCount ) { printf "ERROR: no item of the checklist of %s has the text \"%s\" or begins with it: give its number, or its text as the read shows it. Nothing was written.\n", whoseText, wantText ; exit ; }
		}
	}
	oldText = lineList[itemAt[pickNo]] ; itemBody = itemSay[pickNo] ; statusName = ENVIRON["CHECKLIST_STATUS"] ; formText = ENVIRON["CHECKLIST_FORM"]
	restText = oldText ; sub( / \(in progress: .*$/, "", restText ) ; sub( / \(skipped: .*$/, "", restText ) ; sub( / \[step\]$/, "", restText ) ; sub( / \[parent\]$/, "", restText )
	dueText = "" ; if ( match( restText, / \(due: [^)]*\)$/ ) ) { dueText = substr( restText, RSTART ) ; }
	if ( formText == "" && match( oldText, / \(in progress: .*\)$/ ) ) { formText = substr( oldText, RSTART + 15, RLENGTH - 16 ) ; }
	if ( statusName == "in_progress" && formText == "" ) { printf "ERROR: item %d is not in progress, so status in_progress needs activeForm, the task in the present continuous form. Nothing was written.\n", pickNo ; exit ; }
	if ( statusName == "skipped" && ENVIRON["CHECKLIST_REASON"] == "" ) { printf "ERROR: item %d: status skipped records why the step was not done, so it needs reason. Nothing was written.\n", pickNo ; exit ; }
	gsub( /[\t\r\n]/, " ", formText )
	if ( statusName == "pending" ) { newText = "- [ ] " itemBody dueText ; }
	else if ( statusName == "in_progress" ) { newText = "- [~] " itemBody dueText " (in progress: " formText ")" ; }
	else if ( statusName == "skipped" ) { newText = "- [-] " itemBody " (skipped: " ENVIRON["CHECKLIST_REASON"] ")" ; }
	else { newText = "- [x] " itemBody ; }
	lineList[itemAt[pickNo]] = newText
	for ( atIndex = 1 ; atIndex <= lineNo ; atIndex++ ) { printf "%s\n", lineList[atIndex] > ENVIRON["CHECKLIST_OUT"] ; }
	for ( atIndex = 1 ; atIndex <= itemNo ; atIndex++ ) {
		lineRow = lineList[itemAt[atIndex]]
		if ( lineRow ~ /^- \[x\] / ) { doneCount++ ; } else if ( lineRow ~ /^- \[-\] / ) { skippedCount++ ; } else if ( lineRow ~ /^- \[~\] / || lineRow ~ / \(in progress: .*\)$/ ) { activeCount++ ; } else { openCount++ ; }
	}
	printf "OK: item %d of the checklist of %s is now: %s. The list holds %d item(s): %d pending, %d in progress, %d completed, %d skipped.\n", pickNo, whoseText, newText, itemNo, openCount, activeCount, doneCount, skippedCount + 0
}
