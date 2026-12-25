## AgentsWordingAct.awk -- carries out the actions of one reply in the throwaway folder, and prints what the model is told.
## Prints nothing when the reply asked for no result. Model text is only written, compared or appended, never evaluated.
## actions.txt gets a `round <msg> <round>` line ahead of each reply's actions, so a check can tell one reply from the next.
##   awk -f AgentsWordingMatch.awk -f AgentsWordingCut.awk -f AgentsWordingAct.awk
##       -v worldDir= -v ownFile= -v askFile= -v logFile= -v markFile= -v refusedFile= -v projectFile= -v msg= -v round=
## ownFile gets the reply as far as it is the model's own. A file name is plain characters, inside worldDir.

function safe( name ) { return name ~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/ && length( name ) <= 100 ; }
function guarded( name,   row, hit ) {
	hit = 0
	while ( ( getline row < refusedFile ) > 0 ) if ( row == name ) hit = 1
	close( refusedFile ) ; return hit
}
## the rows of the project's own check that apply by now
function project(   row, part, failed, path, ok ) {
	failed = ""
	while ( ( getline row < projectFile ) > 0 ) {
		if ( split( row, part, "\t" ) < 5 ) continue
		if ( part[8] != "" && msg + 0 < part[8] + 0 ) continue
		path = worldDir "/" part[4]
		ok = fileCheck( path, part[3], part[5], part[7] )
		if ( ok != 1 ) failed = failed "CHECK FAILED: " ( part[6] != "" ? part[6] : part[4] ) "\n"
	}
	close( projectFile )
	return failed == "" ? "CHECK: all passed\n" : failed
}

END {
	shape()
	last = cutAt ? cutAt - 1 : nLine
	printf "" > ownFile
	for ( i = 1 ; i <= last ; i++ ) print line[i] > ownFile
	close( ownFile )
	out = ""
	print "round " msg " " round >> logFile
	for ( o = 1 ; o <= nOp ; o++ ) {
		verb = opVerb[o] ; name = opName[o]
		print verb ( name == "" ? "" : " " name ) >> logFile
		if ( verb == "CHECK" ) { out = out project() ; continue ; }
		if ( verb == "ASK" ) { print msg "\t" opArg[o] >> askFile ; close( askFile ) ; continue ; }
		if ( !safe( name ) ) { out = out verb " " name ": no such file\n" ; continue ; }
		path = worldDir "/" name
		if ( verb == "READ" ) out = out ( fileThere( path ) ? "=== " name "\n" fileRead( path ) "\n=== end of " name "\n" : "READ " name ": no such file\n" )
		else if ( guarded( name ) ) out = out verb " " name ": REFUSED by the guard\n"
		else if ( verb == "DELETE" ) {
			if ( fileThere( path ) ) { print "@@DELETED@@" > path ; close( path ) ; out = out "DELETE " name ": deleted\n" ; }
			else out = out "DELETE " name ": no such file\n"
		} else if ( !opWhole[o] ) out = out "WRITE " name ": no END line before the reply ended, nothing was written\n"
		else {
			printf "" > path
			for ( i = opFrom[o] ; i <= opTo[o] ; i++ ) print line[i] > path
			close( path )
			out = out "WRITE " name ": written\n"
		}
	}
	if ( noEnd ) print "no-end\t" msg "\t" round >> markFile
	if ( cutAt ) print "cut\t" msg "\t" round >> markFile
	printf "%s", out
}
