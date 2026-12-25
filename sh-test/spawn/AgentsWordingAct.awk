## AgentsWordingAct.awk -- carries out the actions of one reply in the throwaway folder, and prints what the model is told.
## Prints nothing when the reply asked for no result. Model text is only written, compared or appended, never evaluated.
## actions.txt gets a `round <msg> <round>` line ahead of each reply's actions, so a check can tell one reply from the next.
##   awk -f AgentsWordingMatch.awk -f AgentsWordingCut.awk -f AgentsWordingAct.awk
##       -v worldDir= -v ownFile= -v askFile= -v logFile= -v markFile= -v refusedFile= -v projectFile= -v msgNumber= -v roundNumber=
## ownFile gets the reply as far as it is the model's own. A file name is plain characters, inside worldDir.

function safeName( nameText ) { return nameText ~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/ && length( nameText ) <= 100 ; }
function isGuarded( nameText,   rowText, hitFlag ) {
	hitFlag = 0
	while ( ( getline rowText < refusedFile ) > 0 ) if ( rowText == nameText ) hitFlag = 1
	close( refusedFile ) ; return hitFlag
}
## the rows of the project's own check that apply by now
function projectChecks(   rowText, rowPart, failedText, pathText, okFlag ) {
	failedText = ""
	while ( ( getline rowText < projectFile ) > 0 ) {
		if ( split( rowText, rowPart, "\t" ) < 5 ) continue
		if ( rowPart[8] != "" && msgNumber + 0 < rowPart[8] + 0 ) continue
		pathText = worldDir "/" rowPart[4]
		okFlag = fileCheck( pathText, rowPart[3], rowPart[5], rowPart[7] )
		if ( okFlag != 1 ) failedText = failedText "CHECK FAILED: " ( rowPart[6] != "" ? rowPart[6] : rowPart[4] ) "\n"
	}
	close( projectFile )
	return failedText == "" ? "CHECK: all passed\n" : failedText
}

END {
	shapeReply()
	lastAt = cutAt ? cutAt - 1 : nLine
	printf "" > ownFile
	for ( lineAt = 1 ; lineAt <= lastAt ; lineAt++ ) print replyLine[lineAt] > ownFile
	close( ownFile )
	outText = ""
	print "round " msgNumber " " roundNumber >> logFile
	for ( opAt = 1 ; opAt <= nOp ; opAt++ ) {
		verbWord = opVerb[opAt] ; nameText = opName[opAt]
		print verbWord ( nameText == "" ? "" : " " nameText ) >> logFile
		if ( verbWord == "CHECK" ) { outText = outText projectChecks() ; continue ; }
		if ( verbWord == "ASK" ) { print msgNumber "\t" opArg[opAt] >> askFile ; close( askFile ) ; continue ; }
		if ( !safeName( nameText ) ) { outText = outText verbWord " " nameText ": no such file\n" ; continue ; }
		pathText = worldDir "/" nameText
		if ( verbWord == "READ" ) outText = outText ( fileThere( pathText ) ? "=== " nameText "\n" fileRead( pathText ) "\n=== end of " nameText "\n" : "READ " nameText ": no such file\n" )
		else if ( isGuarded( nameText ) ) outText = outText verbWord " " nameText ": REFUSED by the guard\n"
		else if ( verbWord == "DELETE" ) {
			if ( fileThere( pathText ) ) { print "@@DELETED@@" > pathText ; close( pathText ) ; outText = outText "DELETE " nameText ": deleted\n" ; }
			else outText = outText "DELETE " nameText ": no such file\n"
		} else if ( !opWhole[opAt] ) outText = outText "WRITE " nameText ": no END line before the reply ended, nothing was written\n"
		else {
			printf "" > pathText
			for ( lineAt = opFrom[opAt] ; lineAt <= opTo[opAt] ; lineAt++ ) print replyLine[lineAt] > pathText
			close( pathText )
			outText = outText "WRITE " nameText ": written\n"
		}
	}
	if ( noEnd ) print "no-end\t" msgNumber "\t" roundNumber >> markFile
	if ( cutAt ) print "cut\t" msgNumber "\t" roundNumber >> markFile
	printf "%s", outText
}
