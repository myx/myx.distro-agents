#!/usr/bin/env awk
# Extracts the answer text: the first line of the first matched reply that is no quote of the
# question -- a ``` fenced block and lines starting with ">" or "&gt;" are skipped, the rule
# AgentsEscalationVerdict.awk reads a verdict by. The rest of that reply, and every later one,
# are clarifications (AgentsPendingReplyClarifications.awk). A reply that is all quote gives
# its first line.
# The reply is its head and every line under it up to the next reply's head, whatever a line
# starts with (`# `, `reaction on the question: `): the rule that reader keeps the rest of it
# by, so the two never differ on which line is the answer.

function firstUnquoted( replyLines, lineTotal,    lineIndex, lineText, inFence, restText, closeAt ) {
	inFence = 0 ; firstText = "" ;
	for ( lineIndex = 1 ; lineIndex <= lineTotal ; lineIndex++ ) {
		lineText = replyLines[lineIndex] ;
		if ( inFence ) {
			closeAt = index( lineText, "```" ) ;
			if ( closeAt == 0 ) { continue ; }
			inFence = 0 ;
			lineText = substr( lineText, closeAt + 3 ) ;
		} else {
			sub( /^[ \t]+/, "", lineText ) ;
			if ( substr( lineText, 1, 3 ) == "```" ) {
				restText = substr( lineText, 4 ) ;
				closeAt = index( restText, "```" ) ;
				if ( closeAt == 0 ) { inFence = 1 ; continue ; }
				lineText = substr( restText, closeAt + 3 ) ;
			}
		}
		sub( /^[ \t]+/, "", lineText ) ;
		if ( lineText == "" || lineText ~ /^(>|&gt;)/ ) { continue ; }
		firstText = lineText ;
		return lineIndex ;
	}
	return 0 ;
}

function printAnswer() {
	if ( firstUnquoted( replyLines, replyCount ) == 0 ) { firstText = replyLines[1] ; }
	print firstText ;
	answerDone = 1 ;
}

/^[0-9]+\.[0-9]+ \| / {
	if ( replyCount > 0 ) { printAnswer() ; exit ; }
	lineText = $0 ; sub(/^[^|]*\| [^|]*\|/, "", lineText) ;
	while ( match(lineText, /^ \[[^]]*\]/) ) { lineText = substr(lineText, RSTART + RLENGTH) ; }
	sub(/^ +/, "", lineText) ;
	replyCount = 1 ; replyLines[1] = lineText ;
	next ;
}
replyCount > 0 { replyLines[++replyCount] = $0 ; }
END { if ( replyCount > 0 && ! answerDone ) { printAnswer() ; } ; }
