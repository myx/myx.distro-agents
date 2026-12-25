#!/usr/bin/env awk
# Reads one rendering of the answers to a question -- AgentsSlackThreadAnswers.awk's shape:
# "<ts> | <user> | <text>" heads, each followed by the rest of that message's lines -- and
# prints the CLARIFICATIONS on its answer, one line per message, as "<ts>\t<user>\t<text>":
# the rest of the message the answer was taken from (-v answerTs=<its ts>), after its answer
# line -- its first line that is no quote of the question (firstUnquoted, the rule
# AgentsEscalationVerdict.awk reads the verdict by) -- then every later message whole. A
# message's lines are folded with " / ". Messages at or before answerTs, the lines ahead of
# the first reply (the question's own reactions) are not
# printed. With the answer a reaction, pass the question's own ts: every reply is then a
# clarification.
# EVERY LINE IS JUDGED BY THE REPLY IT BELONGS TO, never by what the line itself starts with
# (the rule of AgentsSlackThreadAnswersSince.awk). A reply is its head and every line under
# it up to the next head. So a line under a reply's head is that reply's whatever it starts
# with -- `# `, `reaction on the question: ` -- since a person writes such lines. Ended
# at the first such line, a comment was kept only up to it. What is read here is the answers
# alone: a line of the wait's own is left out by the caller, by where it stands.

function secOf( stampText ) { sub( /\..*$/, "", stampText ) ; return ( stampText == "" ? 0 : stampText + 0 ) ; }
function fracOf( stampText ) { if ( stampText !~ /\./ ) { return "000000" ; } sub( /^[^.]*\./, "", stampText ) ; return substr( stampText "000000", 1, 6 ) ; }
function newerThan( leftStamp, rightStamp ) {
	if ( secOf( leftStamp ) != secOf( rightStamp ) ) { return secOf( leftStamp ) > secOf( rightStamp ) ; }
	return fracOf( leftStamp ) > fracOf( rightStamp ) ;
}

## The first line of replyLines[1..lineCount] that is no quote heading the reply: blank lines, lines
## starting with ">" or "&gt;", and a ``` fenced block are skipped. Returns its index, 0 when
## every line is a quote. The same rule as AgentsEscalationVerdict.awk.
function firstUnquoted( replyLines, lineCount,    lineIndex, lineText, inFence, afterFence, closeAt ) {
	inFence = 0 ;
	for ( lineIndex = 1 ; lineIndex <= lineCount ; lineIndex++ ) {
		lineText = replyLines[lineIndex] ;
		if ( inFence ) {
			closeAt = index( lineText, "```" ) ;
			if ( closeAt == 0 ) { continue ; }
			inFence = 0 ;
			lineText = substr( lineText, closeAt + 3 ) ;
		} else {
			sub( /^[ \t]+/, "", lineText ) ;
			if ( substr( lineText, 1, 3 ) == "```" ) {
				afterFence = substr( lineText, 4 ) ;
				closeAt = index( afterFence, "```" ) ;
				if ( closeAt == 0 ) { inFence = 1 ; continue ; }
				lineText = substr( afterFence, closeAt + 3 ) ;
			}
		}
		sub( /^[ \t]+/, "", lineText ) ;
		if ( lineText == "" || lineText ~ /^(>|&gt;)/ ) { continue ; }
		return lineIndex ;
	}
	return 0 ;
}

function flushReply(    fromIndex, lineIndex, lineText ) {
	if ( curTs != "" ) {
		fromIndex = 1 ;
		if ( curIsAnswer ) { fromIndex = firstUnquoted( curLine, curCount ) + 1 ; if ( fromIndex == 1 ) { fromIndex = curCount + 1 ; } ; }
		lineText = "" ;
		for ( lineIndex = fromIndex ; lineIndex <= curCount ; lineIndex++ ) {
			if ( curLine[lineIndex] ~ /^[ \t]*$/ ) { continue ; }
			lineText = ( lineText == "" ? curLine[lineIndex] : lineText " / " curLine[lineIndex] ) ;
		}
		if ( lineText != "" ) { printf "%s\t%s\t%s\n", curTs, curUser, lineText ; }
	}
	curTs = "" ; curUser = "" ; curCount = 0 ; curIsAnswer = 0 ; inMessage = 0 ;
}

/^[0-9]+\.[0-9]+ \| / {
	flushReply() ;
	headUser = $0 ; sub( /^[^|]*\| /, "", headUser ) ; sub( / \|.*$/, "", headUser ) ;
	headText = $0 ; sub( /^[^|]*\| [^|]*\|/, "", headText ) ;
	while ( match( headText, /^ \[[^]]*\]/ ) ) { headText = substr( headText, RSTART + RLENGTH ) ; }
	sub( /^ +/, "", headText ) ;
	if ( $1 == answerTs || answerTs == "" || newerThan( $1, answerTs ) ) {
		curTs = $1 ; curUser = headUser ; curIsAnswer = ( $1 == answerTs ) ; inMessage = 1 ;
		curCount = 1 ; curLine[1] = headText ;
	}
	next ;
}
inMessage { curLine[++curCount] = $0 ; }
END { flushReply() ; }
