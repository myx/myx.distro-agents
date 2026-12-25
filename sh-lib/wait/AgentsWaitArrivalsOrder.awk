#!/usr/bin/env awk

# Prints what the sources of a Wait brought, after the floor: the messages of all of them together in one group, sorted
# by time, each naming the source it came from, and consecutive messages of one source under one `# arrived on: <source>` line, so
# the readers of those blocks (AgentsHarnessAskResolveWaitAskResolve and the rest) read them as they always did. Read with -v manifestFile=<file>:
# a line `<position><TAB><source><TAB><rendering file>` for each source that arrived, in the order the wait asked them.
#
# A Slack source's rendering is split at its message heads (`<ts> | <user> |...`) and its messages take their places by ts. Any other
# source -- an ask, a file, an inbox or a board listing, a scan, the tags -- is one block, whole, never cut or merged with a neighbour:
# it takes the place of its newest message where its rendering has one, and goes after the dated ones in the order asked where it
# has none. A line of a rendering that reads as a mark of this wait's own is printed one space in. Every closing brace is preceded
# by a `;`.
#
# THE HUMAN-OWNER'S MESSAGES COME FIRST (-v ownerId=<his Slack user id>): a Slack message whose head names his account takes its place
# before every other arrival, his among themselves by time, so a run reads what he just wrote first. A source's lines ahead of its first
# message stay at the very front. With no owner given, the order is by time alone.
#
# AN INBOX BLOCK CLOSES WITH ITS INSTRUCTION, the environment's `INBOX_LINE`: the one line magic-librarian words, saying what
# the run does with each unprocessed item it was just handed. It stands inside the block, after the last item, so the reader meets
# it there. IT COMES THROUGH THE ENVIRONMENT, NEVER `-v`, which decodes a backslash out of the value before the program sees it
# (reference/shell.md): the wording is the librarian's and may one day carry one.

function keyOf(stampText,   secText, fracText) {
	secText = stampText ;
	sub(/\..*$/, "", secText) ;
	fracText = stampText ;
	if ( fracText !~ /\./ ) { fracText = "000000" ; } else { sub(/^[^.]*\./, "", fracText) ; }
	while ( length(fracText) < 6 ) { fracText = fracText "0" ; }
	fracText = substr(fracText, 1, 6) ;
	while ( length(secText) < 12 ) { secText = "0" secText ; }
	return secText "." fracText ;
}

function addUnit(sourceName, sortKey, wholeFlag, lineFrom, lineTo, contentName,   spareAt) {
	unitCount++ ;
	uSource[unitCount] = sourceName ;
	uKey[unitCount] = sortKey ;
	uWhole[unitCount] = wholeFlag ;
	uFrom[unitCount] = lineFrom ;
	uTo[unitCount] = lineTo ;
	uName[unitCount] = contentName ;
}

function neutralLine(lineText) {
	return ( lineText ~ /^(WAIT-|# --- |# arrived on: )/ ) ? " " lineText : lineText ;
}

BEGIN {
	unitCount = 0 ;
	lateKey = "999999999999.999999" ;
	inboxLine = ENVIRON["INBOX_LINE"] ;
	while ( ( getline manifestLine < manifestFile ) > 0 ) {
		split(manifestLine, partList, "\t") ;
		sourceName = partList[2] ;
		renderFile = partList[3] ;
		lineCount = 0 ;
		while ( ( getline readText < renderFile ) > 0 ) { lineCount++ ; bodyLine[renderFile, lineCount] = readText ; }
		close(renderFile) ;
		lineTotal[renderFile] = lineCount ;
		newestKey = "" ;
		for ( rowAt = 1 ; rowAt <= lineCount ; rowAt++ ) {
			if ( bodyLine[renderFile, rowAt] ~ /^[0-9]+\.[0-9]+ \| / ) {
				headStamp = bodyLine[renderFile, rowAt] ;
				sub(/ .*$/, "", headStamp) ;
				if ( newestKey == "" || keyOf(headStamp) > newestKey ) { newestKey = keyOf(headStamp) ; }
			}
		}
		if ( sourceName ~ /^slack:/ && newestKey != "" ) {
			fromAt = 0 ;
			for ( rowAt = 1 ; rowAt <= lineCount + 1 ; rowAt++ ) {
				isHead = ( rowAt <= lineCount && bodyLine[renderFile, rowAt] ~ /^[0-9]+\.[0-9]+ \| / ) ;
				if ( isHead || rowAt == lineCount + 1 ) {
					if ( fromAt > 0 ) { addUnit(sourceName, headKey, 0, fromAt, rowAt - 1, renderFile) ; }
					if ( isHead ) {
						headStamp = bodyLine[renderFile, rowAt] ;
						sub(/ .*$/, "", headStamp) ;
						headUser = bodyLine[renderFile, rowAt] ;
						sub(/^[^|]*\| */, "", headUser) ;
						sub(/ *\|.*$/, "", headUser) ;
						headKey = ( ( ownerId != "" && headUser == ownerId ) ? "0" : "1" ) keyOf(headStamp) ;
						fromAt = rowAt ;
					}
				}
			}
			# lines ahead of the first head, if there are any, stand as a block of their own, first
			firstHead = 0 ;
			for ( rowAt = 1 ; rowAt <= lineCount && firstHead == 0 ; rowAt++ ) {
				if ( bodyLine[renderFile, rowAt] ~ /^[0-9]+\.[0-9]+ \| / ) { firstHead = rowAt ; }
			}
			if ( firstHead > 1 ) { addUnit(sourceName, "0000000000000.000000", 1, 1, firstHead - 1, renderFile) ; }
		} else {
			addUnit(sourceName, "1" ( ( newestKey == "" ) ? lateKey : newestKey ), 1, 1, lineCount, renderFile) ;
		}
	}
	# a stable insertion sort by key
	for ( unitAt = 2 ; unitAt <= unitCount ; unitAt++ ) {
		moveKey = uKey[unitAt] ; moveSource = uSource[unitAt] ; moveWhole = uWhole[unitAt] ; moveFrom = uFrom[unitAt] ; moveTo = uTo[unitAt] ; moveName = uName[unitAt] ;
		shiftAt = unitAt - 1 ;
		while ( shiftAt >= 1 && uKey[shiftAt] > moveKey ) {
			uKey[shiftAt + 1] = uKey[shiftAt] ; uSource[shiftAt + 1] = uSource[shiftAt] ; uWhole[shiftAt + 1] = uWhole[shiftAt] ; uFrom[shiftAt + 1] = uFrom[shiftAt] ; uTo[shiftAt + 1] = uTo[shiftAt] ; uName[shiftAt + 1] = uName[shiftAt] ;
			shiftAt-- ;
		}
		uKey[shiftAt + 1] = moveKey ; uSource[shiftAt + 1] = moveSource ; uWhole[shiftAt + 1] = moveWhole ; uFrom[shiftAt + 1] = moveFrom ; uTo[shiftAt + 1] = moveTo ; uName[shiftAt + 1] = moveName ;
	}
	blockOpen = 0 ;
	currentSource = "" ;
	openInbox = 0 ;
	for ( unitAt = 1 ; unitAt <= unitCount ; unitAt++ ) {
		if ( uWhole[unitAt] || uSource[unitAt] != currentSource || ! blockOpen ) {
			if ( blockOpen ) {
				if ( openInbox && inboxLine != "" ) { print inboxLine ; }
				print "# --- end ---" ;
			}
			print "# arrived on: " uSource[unitAt] ;
			print "# --- what that source holds now follows ---" ;
			blockOpen = 1 ;
			currentSource = ( uWhole[unitAt] ) ? "" : uSource[unitAt] ;
			openInbox = ( uSource[unitAt] ~ /^(inbox|inquiries):/ ) ? 1 : 0 ;
		}
		for ( rowAt = uFrom[unitAt] ; rowAt <= uTo[unitAt] ; rowAt++ ) { print neutralLine(bodyLine[uName[unitAt], rowAt]) ; }
	}
	if ( blockOpen ) {
		if ( openInbox && inboxLine != "" ) { print inboxLine ; }
		print "# --- end ---" ;
	}
	exit ;
}
