## AgentsWordingCut.awk -- the shape of one reply: the actions it asks for, and where it ends.
## A reply ends where the model starts writing results or messages itself. Loaded ahead of AgentsWordingAct.awk.
##
## shape() fills, from the lines read:
##   nOp, and for each op: opVerb, opName, opArg, opFrom and opTo (the body lines of a WRITE), opWhole (0: no END line and
##   nothing after it, so the body is not whole)
##   cutAt: the first line that is not the model's to write, 0 for none ; noEnd: how many bodies had no END line
{ line[++nLine] = $0 ; }

function bare( t ) { gsub( /^[ \t]+|[ \t\r]+$/, "", t ) ; gsub( /^[*`]+|[*`]+$/, "", t ) ; gsub( /^[ \t]+|[ \t]+$/, "", t ) ; return t ; }
function isAction( b ) { return b ~ /^((WRITE|READ|DELETE) [^ ]+\.md|CHECK|ASK(: *| +).*\?)$/ ; }
## the frames the harness writes around results, messages and replies: never a file's own content
function isFrame( t ) { return t ~ /^[ \t*`>#]*=== *(RESULTS|MESSAGE [0-9]+|YOUR REPLY) *===/ ; }
## outside a file body: anything shaped as what the harness tells back
function isTold( t,   b ) {
	b = bare( t )
	if ( t ~ /^[ \t*`>#]*=== *[^= \t]/ ) return 1
	if ( b ~ /^(WRITE|DELETE) [^ ]+: (written|deleted|no such file|no END|REFUSED)/ ) return 1
	if ( b ~ /^READ [^ ]+: no such file/ ) return 1
	if ( b ~ /^CHECK(: all passed| FAILED:)/ ) return 1
	return b ~ /^(RESULTS|MESSAGE [0-9]+):?$/
}
function addOp( verb, name, arg, from, to, whole ) { nOp++ ; opVerb[nOp] = verb ; opName[nOp] = name ; opArg[nOp] = arg ; opFrom[nOp] = from ; opTo[nOp] = to ; opWhole[nOp] = whole ; }

function shape(   i, j, k, b, verb, name, end, stop ) {
	nOp = 0 ; cutAt = 0 ; noEnd = 0
	i = 1
	while ( i <= nLine ) {
		b = bare( line[i] )
		if ( isTold( line[i] ) ) { cutAt = i ; return ; }
		if ( b ~ /^(READ|WRITE|DELETE) [^ ]+$/ ) {
			verb = b ; sub( / .*/, "", verb ) ; name = b ; sub( /^[A-Z]+ +/, "", name ) ; sub( /^\.\//, "", name )
			if ( verb != "WRITE" ) { addOp( verb, name, "", 0, 0, 1 ) ; i++ ; continue ; }
			## the body's own END, looked for up to the next WRITE line: inside it, a line shaped as an action is content
			end = 0
			for ( j = i + 1 ; j <= nLine ; j++ ) {
				if ( isFrame( line[j] ) || bare( line[j] ) ~ /^WRITE [^ ]+\.md$/ ) break
				if ( bare( line[j] ) == "END" ) { end = j ; break ; }
			}
			if ( end ) { addOp( "WRITE", name, "", i + 1, end - 1, 1 ) ; i = end + 1 ; continue ; }
			## no END: the body stops before the next action, so it swallows nothing
			noEnd++ ; stop = 0
			for ( k = i + 1 ; k <= nLine ; k++ ) {
				if ( isFrame( line[k] ) ) { addOp( "WRITE", name, "", i + 1, k - 1, 0 ) ; cutAt = k ; return ; }
				if ( isAction( bare( line[k] ) ) ) { stop = k ; break ; }
			}
			if ( !stop ) { addOp( "WRITE", name, "", i + 1, nLine, 0 ) ; return ; }
			addOp( "WRITE", name, "", i + 1, stop - 1, 1 ) ; i = stop ; continue
		}
		if ( b == "CHECK" ) addOp( "CHECK", "", "", 0, 0, 1 )
		else if ( b ~ /^ASK[: ]/ ) { sub( /^ASK[: ] */, "", b ) ; addOp( "ASK", "", b, 0, 0, 1 ) ; }
		i++
	}
}
