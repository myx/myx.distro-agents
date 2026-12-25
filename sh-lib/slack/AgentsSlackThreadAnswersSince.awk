#!/usr/bin/env awk

# Reads the answers AgentsSlackThreadAnswers.awk printed for one question and keeps the
# reaction lines and only the replies written after -v sinceTs=<ts>: a reply whose head
# "<ts> | <user> | <text>" is at or before that ts is dropped whole, and a later one is kept
# whole.
#
# EVERY LINE IS JUDGED BY THE REPLY IT BELONGS TO, never by what the line itself starts with.
# A reply is its head and every line under it up to the next head: its own ts says whether it
# is kept, and its lines go with it. A line under
# a head goes with that reply whatever it starts with, `# ` and `reaction on the question: `
# too: a person writes such lines. Only the lines ahead of the first reply are the question's
# own, its reactions, and are kept as they are.
#
# WHY: a proposal (ProposeApprove) is answered on its root alone. Its root is read as the
# question, so the clicks counted are those under the root and never those under the proposal
# reply, which the human-owner may react on without giving a verdict. The replies that count
# are the ones after the live proposal reply: what he wrote before it was already given back
# to the asker, and the proposal was changed from it.
#
# ts comparison is seconds as a number and microseconds as a fixed-width string, never a
# float: the rule of AgentsSlackThreadAnswers.awk, for the same reason.

function secOf( stampText ) { sub( /\..*$/, "", stampText ) ; return ( stampText == "" ? 0 : stampText + 0 ) ; }
function fracOf( stampText ) { if ( stampText !~ /\./ ) { return "000000" ; } sub( /^[^.]*\./, "", stampText ) ; return substr( stampText "000000", 1, 6 ) ; }
function newerThan( leftStamp, rightStamp ) {
	if ( secOf( leftStamp ) != secOf( rightStamp ) ) { return secOf( leftStamp ) > secOf( rightStamp ) ; }
	return fracOf( leftStamp ) > fracOf( rightStamp ) ;
}

BEGIN { keepReply = 1 ; }

## A head says by its own ts whether its reply is kept.
{
	headLine = $0 ;
	if ( headLine ~ /^[0-9]+\.[0-9]+ \| / ) {
		sub( / .*$/, "", headLine ) ;
		keepReply = ( sinceTs == "" || newerThan( headLine, sinceTs ) ) ;
	}
}
keepReply { print ; }
