## AgentsWordingCut.awk -- the shape of one reply: the actions it asks for, and where it ends.
## A reply ends where the model starts writing results or messages itself. Loaded ahead of AgentsWordingAct.awk.
##
## shapeReply() fills, from the lines read:
##   nOp, and for each op: opVerb, opName, opArg, opFrom and opTo (the body lines of a WRITE), opWhole (0: no END line and
##   nothing after it, so the body is not whole)
##   cutAt: the first line that is not the model's to write, 0 for none ; noEnd: how many bodies had no END line
{ replyLine[++nLine] = $0 ; }

function bareLine( rawText ) { gsub( /^[ \t]+|[ \t\r]+$/, "", rawText ) ; gsub( /^[*`]+|[*`]+$/, "", rawText ) ; gsub( /^[ \t]+|[ \t]+$/, "", rawText ) ; return rawText ; }
function isAction( bareText ) { return bareText ~ /^((WRITE|READ|DELETE) [^ ]+\.md|CHECK|ASK(: *| +).*\?)$/ ; }
## the frames the harness writes around results, messages and replies: never a file's own content
function isFrame( rawText ) { return rawText ~ /^[ \t*`>#]*=== *(RESULTS|MESSAGE [0-9]+|YOUR REPLY) *===/ ; }
## outside a file body: anything shaped as what the harness tells back
function isTold( rawText,   bareText ) {
	bareText = bareLine( rawText )
	if ( rawText ~ /^[ \t*`>#]*=== *[^= \t]/ ) return 1
	if ( bareText ~ /^(WRITE|DELETE) [^ ]+: (written|deleted|no such file|no END|REFUSED)/ ) return 1
	if ( bareText ~ /^READ [^ ]+: no such file/ ) return 1
	if ( bareText ~ /^CHECK(: all passed| FAILED:)/ ) return 1
	return bareText ~ /^(RESULTS|MESSAGE [0-9]+):?$/
}
function addOp( verbWord, nameText, argText, fromAt, toAt, wholeFlag ) { nOp++ ; opVerb[nOp] = verbWord ; opName[nOp] = nameText ; opArg[nOp] = argText ; opFrom[nOp] = fromAt ; opTo[nOp] = toAt ; opWhole[nOp] = wholeFlag ; }

function shapeReply(   lineAt, endScanAt, bodyScanAt, bareText, verbWord, nameText, endAt, stopAt ) {
	nOp = 0 ; cutAt = 0 ; noEnd = 0
	lineAt = 1
	while ( lineAt <= nLine ) {
		bareText = bareLine( replyLine[lineAt] )
		if ( isTold( replyLine[lineAt] ) ) { cutAt = lineAt ; return ; }
		if ( bareText ~ /^(READ|WRITE|DELETE) [^ ]+$/ ) {
			verbWord = bareText ; sub( / .*/, "", verbWord ) ; nameText = bareText ; sub( /^[A-Z]+ +/, "", nameText ) ; sub( /^\.\//, "", nameText )
			if ( verbWord != "WRITE" ) { addOp( verbWord, nameText, "", 0, 0, 1 ) ; lineAt++ ; continue ; }
			## the body's own END, looked for up to the next WRITE line: inside it, a line shaped as an action is content
			endAt = 0
			for ( endScanAt = lineAt + 1 ; endScanAt <= nLine ; endScanAt++ ) {
				if ( isFrame( replyLine[endScanAt] ) || bareLine( replyLine[endScanAt] ) ~ /^WRITE [^ ]+\.md$/ ) break
				if ( bareLine( replyLine[endScanAt] ) == "END" ) { endAt = endScanAt ; break ; }
			}
			if ( endAt ) { addOp( "WRITE", nameText, "", lineAt + 1, endAt - 1, 1 ) ; lineAt = endAt + 1 ; continue ; }
			## no END: the body stops before the next action, so it swallows nothing
			noEnd++ ; stopAt = 0
			for ( bodyScanAt = lineAt + 1 ; bodyScanAt <= nLine ; bodyScanAt++ ) {
				if ( isFrame( replyLine[bodyScanAt] ) ) { addOp( "WRITE", nameText, "", lineAt + 1, bodyScanAt - 1, 0 ) ; cutAt = bodyScanAt ; return ; }
				if ( isAction( bareLine( replyLine[bodyScanAt] ) ) ) { stopAt = bodyScanAt ; break ; }
			}
			if ( !stopAt ) { addOp( "WRITE", nameText, "", lineAt + 1, nLine, 0 ) ; return ; }
			addOp( "WRITE", nameText, "", lineAt + 1, stopAt - 1, 1 ) ; lineAt = stopAt ; continue
		}
		if ( bareText == "CHECK" ) addOp( "CHECK", "", "", 0, 0, 1 )
		else if ( bareText ~ /^ASK[: ]/ ) { sub( /^ASK[: ] */, "", bareText ) ; addOp( "ASK", "", bareText, 0, 0, 1 ) ; }
		lineAt++
	}
}
